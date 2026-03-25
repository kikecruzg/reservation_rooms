module Api
  module V1
    class ReservationsController < BaseController
      before_action :set_reservation, only: [:show, :cancel]

      def index
        reservations = Reservation.all
        reservations = reservations.for_room(params[:room_id]) if params[:room_id]
        reservations = reservations.for_user(params[:user_id]) if params[:user_id]
        reservations = reservations.active                      if params[:active] == "true"
        reservations = reservations.future                      if params[:future] == "true"
        render json: reservations
      end

      def show
        render json: @reservation
      end

      # BR7 – recurring reservations are created atomically
      def create
        base_params = reservation_params

        occurrences = build_occurrences(base_params)
        return if occurrences.nil?  # nil means a parse error was already rendered

        errors = validate_all(occurrences) + check_batch_br5(occurrences)

        if errors.any?
          render json: { errors: errors }, status: :unprocessable_content
          return
        end

        saved = Reservation.transaction { occurrences.each { |r| r.save!(validate: false) } }
        render json: occurrences, status: :created
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: [e.message] }, status: :unprocessable_content
      end

      # BR6 – can only cancel if more than 60 minutes remain before start
      def cancel
        if @reservation.status == "cancelled"
          render json: { error: "Reservation is already cancelled" }, status: :unprocessable_content
          return
        end

        if @reservation.starts_at <= 60.minutes.from_now
          render json: { error: "Reservations can only be cancelled more than 60 minutes before start time" },
                 status: :unprocessable_content
          return
        end

        if @reservation.update(status: "cancelled")
          render json: @reservation
        else
          render_unprocessable(@reservation)
        end
      end

      private

      def set_reservation
        @reservation = Reservation.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render_not_found("Reservation")
      end

      def reservation_params
        params.require(:reservation).permit(
          :user_id, :room_id, :starts_at, :ends_at,
          :status, :recurring, :recurring_until
        )
      end

      # Build one or many Reservation objects depending on recurring type
      def build_occurrences(base_params)
        starts_str = base_params[:starts_at].to_s
        ends_str   = base_params[:ends_at].to_s

        starts_at = starts_str.present? ? Time.zone.parse(starts_str) : nil
        ends_at   = ends_str.present?   ? Time.zone.parse(ends_str)   : nil

        recurring       = base_params[:recurring]
        recurring_until = base_params[:recurring_until].present? ? Date.parse(base_params[:recurring_until].to_s) : nil
        duration        = (starts_at && ends_at) ? ends_at - starts_at : 3600

        dates = case recurring
                when "daily"
                  recurring_until && starts_at ? (starts_at.to_date..recurring_until).to_a : [starts_at&.to_date]
                when "weekly"
                  recurring_until && starts_at ? (starts_at.to_date..recurring_until).step(7).to_a : [starts_at&.to_date]
                else
                  [starts_at&.to_date]
                end

        dates.map do |date|
          occ_start = date ? (starts_at || Time.current).change(year: date.year, month: date.month, day: date.day) : starts_at
          occ_end   = occ_start ? occ_start + duration : ends_at

          Reservation.new(
            base_params.to_h.except("starts_at", "ends_at").merge(
              "starts_at"       => occ_start,
              "ends_at"         => occ_end,
              "recurring_until" => recurring_until
            )
          )
        end
      end

      # Validate all occurrences; BR5 is skipped here (handled by check_batch_br5)
      def validate_all(occurrences)
        occurrences.flat_map.with_index do |r, i|
          r.skip_br5_validation = true
          r.valid?
          r.skip_br5_validation = false
          r.errors.full_messages.map { |msg| "Occurrence #{i + 1}: #{msg}" }
        end
      end

      # BR5 – batch-aware check: existing + new total must not exceed 3 for non-admins
      def check_batch_br5(occurrences)
        occurrences.group_by(&:user_id).flat_map do |user_id, user_occs|
          user = User.find_by(id: user_id)
          next [] if user.nil? || user.role == "admin"

          existing  = Reservation.active.future.where(user_id: user_id).count
          new_count = user_occs.size
          total     = existing + new_count

          if total > 3
            ["Would create #{new_count} reservation(s), but user already has #{existing} active (maximum 3 for non-admin users)"]
          else
            []
          end
        end
      end
    end
  end
end
