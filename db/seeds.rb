puts "Limpiando datos existentes..."
Reservation.destroy_all
Room.destroy_all
User.destroy_all

# Rooms
puts "Creando salas..."
rooms = [
  { name: "Sala Azul",    capacity: 4  },
  { name: "Sala Verde",   capacity: 8  },
  { name: "Sala Roja",    capacity: 12 },
  { name: "Sala Blanca",  capacity: 20 },
  { name: "Sala Negra",   capacity: 6  }
].map { |attrs| Room.create!(attrs) }

# Users
puts "Creando usuarios..."
admin = User.create!(name: "Admin Principal", email: "admin@reservations.com", role: "admin", max_capacity_allowed: 100)

users = [
  { name: "Carlos Méndez",   email: "carlos@example.com",  role: "user", max_capacity_allowed: 8  },
  { name: "Laura Sánchez",   email: "laura@example.com",   role: "user", max_capacity_allowed: 12 },
  { name: "Miguel Torres",   email: "miguel@example.com",  role: "user", max_capacity_allowed: 6  },
  { name: "Sofía Ramírez",   email: "sofia@example.com",   role: "user", max_capacity_allowed: 20 },
  { name: "Diego Flores",    email: "diego@example.com",   role: "user", max_capacity_allowed: 4  }
].map { |attrs| User.create!(attrs) }

all_users = [ admin, *users ]

# Reservations
puts "Creando reservaciones..."

# Reservaciones futuras confirmadas
Reservation.create!(user: users[0], room: rooms[0], starts_at: 1.day.from_now.change(hour: 9),  ends_at: 1.day.from_now.change(hour: 10), status: "confirmed", recurring: "none")
Reservation.create!(user: users[1], room: rooms[1], starts_at: 1.day.from_now.change(hour: 11), ends_at: 1.day.from_now.change(hour: 13), status: "confirmed", recurring: "none")
Reservation.create!(user: users[2], room: rooms[2], starts_at: 2.days.from_now.change(hour: 14), ends_at: 2.days.from_now.change(hour: 16), status: "confirmed", recurring: "none")
Reservation.create!(user: users[3], room: rooms[3], starts_at: 3.days.from_now.change(hour: 10), ends_at: 3.days.from_now.change(hour: 12), status: "confirmed", recurring: "weekly")
Reservation.create!(user: users[4], room: rooms[4], starts_at: 3.days.from_now.change(hour: 15), ends_at: 3.days.from_now.change(hour: 17), status: "confirmed", recurring: "daily")

# Reservaciones futuras con recurrencia
Reservation.create!(user: admin,    room: rooms[0], starts_at: 4.days.from_now.change(hour: 9),  ends_at: 4.days.from_now.change(hour: 10), status: "confirmed", recurring: "weekly", recurring_until: 4.weeks.from_now.to_date)
Reservation.create!(user: users[1], room: rooms[2], starts_at: 5.days.from_now.change(hour: 13), ends_at: 5.days.from_now.change(hour: 14), status: "confirmed", recurring: "daily",  recurring_until: 2.weeks.from_now.to_date)

# Reservaciones canceladas
Reservation.create!(user: users[0], room: rooms[1], starts_at: 2.days.from_now.change(hour: 10), ends_at: 2.days.from_now.change(hour: 11), status: "cancelled", recurring: "none")
Reservation.create!(user: users[3], room: rooms[4], starts_at: 6.days.from_now.change(hour: 16), ends_at: 6.days.from_now.change(hour: 18), status: "cancelled", recurring: "none")

# Reservaciones pasadas
Reservation.create!(user: users[2], room: rooms[0], starts_at: 2.days.ago.change(hour: 9),  ends_at: 2.days.ago.change(hour: 10),  status: "confirmed", recurring: "none")
Reservation.create!(user: users[4], room: rooms[3], starts_at: 5.days.ago.change(hour: 14), ends_at: 5.days.ago.change(hour: 16), status: "confirmed", recurring: "none")

puts ""
puts "Seed completado:"
puts "  #{Room.count} salas"
puts "  #{User.count} usuarios (#{User.where(role: 'admin').count} admin, #{User.where(role: 'user').count} users)"
puts "  #{Reservation.count} reservaciones (#{Reservation.where(status: 'confirmed').count} confirmadas, #{Reservation.where(status: 'cancelled').count} canceladas)"
