class CreateReservations < ActiveRecord::Migration[8.1]
  def change
    create_table :reservations do |t|
      t.references :user, null: false, foreign_key: true
      t.references :room, null: false, foreign_key: true
      t.datetime :starts_at
      t.datetime :ends_at
      t.string :status
      t.string :recurring
      t.date :recurring_until

      t.timestamps
    end
  end
end
