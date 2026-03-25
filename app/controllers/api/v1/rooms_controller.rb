module Api
  module V1
    class RoomsController < BaseController
      before_action :set_room, only: [:show, :availability]
      before_action :require_admin!, only: [:create]

      def index
        render json: Room.all
      end

      def show
        render json: @room
      end

      def create
        room = Room.new(room_params)
        if room.save
          render json: room, status: :created
        else
          render_unprocessable(room)
        end
      end

      # GET /api/v1/rooms/:id/availability?date=YYYY-MM-DD
      def availability
        date = params[:date] ? Date.parse(params[:date]) : Date.today

        day_start = date.in_time_zone.change(hour: 9,  min: 0, sec: 0)
        day_end   = date.in_time_zone.change(hour: 18, min: 0, sec: 0)

        reservations = @room.reservations.active.overlapping(day_start, day_end)

        render json: {
          room: @room,
          date: date,
          available: reservations.none?,
          reservations: reservations
        }
      end

      private

      def set_room
        @room = Room.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render_not_found("Room")
      end

      def room_params
        params.require(:room).permit(:name, :capacity)
      end
    end
  end
end
