# Reservation Rooms API

API REST para gestión de reservaciones de salas de reuniones. Construida con Rails 8.1 y PostgreSQL. No tiene capa de autenticación: el usuario se identifica mediante el header `X-User-Id`.

---

## Setup

```bash
bin/setup          # instala dependencias y prepara la base de datos
bin/rails db:seed  # carga datos de prueba
bin/dev            # inicia el servidor en http://localhost:3000
```

### Tests

```bash
bundle exec rspec                                          # todos los tests
bundle exec rspec spec/models/                             # solo modelos
bundle exec rspec spec/requests/                           # solo controladores
bundle exec rspec spec/models/reservation_spec.rb:55       # un ejemplo específico
```

---

## Autenticación

No hay sesiones. Para endpoints que requieren identidad (crear sala, crear reservación), envía el header:

```
X-User-Id: <id_del_usuario>
```

---

## Datos de prueba (seeds)

Los seeds crean los siguientes recursos listos para usar:

### Usuarios

| Nombre          | Email                   | Rol   | max_capacity_allowed |
|-----------------|-------------------------|-------|----------------------|
| Admin Principal | admin@reservations.com  | admin | 100                  |
| Carlos Méndez   | carlos@example.com      | user  | 8                    |
| Laura Sánchez   | laura@example.com       | user  | 12                   |
| Miguel Torres   | miguel@example.com      | user  | 6                    |
| Sofía Ramírez   | sofia@example.com       | user  | 20                   |
| Diego Flores    | diego@example.com       | user  | 4                    |

> Los IDs reales dependen de la base de datos. Consúltalos con `GET /api/v1/users`.

### Salas

| Nombre      | Capacidad |
|-------------|-----------|
| Sala Azul   | 4         |
| Sala Verde  | 8         |
| Sala Roja   | 12        |
| Sala Blanca | 20        |
| Sala Negra  | 6         |

---

## Endpoints y ejemplos

### Usuarios

```bash
# Listar
curl http://localhost:3000/api/v1/users

# Ver uno
curl http://localhost:3000/api/v1/users/1

# Crear
curl -X POST http://localhost:3000/api/v1/users \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "name": "Juan Pérez",
      "email": "juan@example.com",
      "role": "user",
      "max_capacity_allowed": 10
    }
  }'
```

---

### Salas

```bash
# Listar
curl http://localhost:3000/api/v1/rooms

# Ver una
curl http://localhost:3000/api/v1/rooms/1

# Crear (requiere admin via X-User-Id)
curl -X POST http://localhost:3000/api/v1/rooms \
  -H "Content-Type: application/json" \
  -H "X-User-Id: 1" \
  -d '{"room": {"name": "Sala Nueva", "capacity": 15}}'

# Disponibilidad por fecha
curl "http://localhost:3000/api/v1/rooms/1/availability?date=2026-04-07"
```

Respuesta de disponibilidad:
```json
{
  "room": { "id": 1, "name": "Sala Azul", "capacity": 4 },
  "date": "2026-04-07",
  "available": true,
  "reservations": []
}
```

---

### Reservaciones

```bash
# Listar todas
curl http://localhost:3000/api/v1/reservations

# Filtros disponibles: active=true, future=true, room_id=N, user_id=N
curl "http://localhost:3000/api/v1/reservations?active=true&future=true"
curl "http://localhost:3000/api/v1/reservations?room_id=1"
curl "http://localhost:3000/api/v1/reservations?user_id=2"

# Ver una
curl http://localhost:3000/api/v1/reservations/1

# Cancelar (BR6: solo si faltan más de 60 min)
curl -X PATCH http://localhost:3000/api/v1/reservations/1/cancel
```

#### Crear reservación simple
```bash
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{
    "reservation": {
      "user_id": 5,
      "room_id": 1,
      "starts_at": "2026-04-07T10:00:00",
      "ends_at":   "2026-04-07T11:00:00",
      "status":    "confirmed",
      "recurring": "none"
    }
  }'
```

#### Crear reservación recurrente (BR7)
Genera una ocurrencia por semana hasta `recurring_until`. Si **cualquier** ocurrencia viola una regla, no se crea ninguna.

```bash
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{
    "reservation": {
      "user_id":         1,
      "room_id":         2,
      "starts_at":       "2026-04-07T14:00:00",
      "ends_at":         "2026-04-07T15:00:00",
      "status":          "confirmed",
      "recurring":       "weekly",
      "recurring_until": "2026-04-28"
    }
  }'
```

---

## Reglas de negocio — casos de prueba

### BR1 – Sin solapamiento de reservaciones

```bash
# 1. Crea una reservación en Sala Roja
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 5, "room_id": 3, "starts_at": "2026-04-07T10:00:00", "ends_at": "2026-04-07T12:00:00", "status": "confirmed", "recurring": "none"}}'

# 2. Intenta reservar la misma sala en horario solapado → 422
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 3, "room_id": 3, "starts_at": "2026-04-07T11:00:00", "ends_at": "2026-04-07T13:00:00", "status": "confirmed", "recurring": "none"}}'
```

---

### BR2 – Máximo 4 horas

```bash
# 5 horas de duración → 422
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 5, "room_id": 1, "starts_at": "2026-04-07T09:00:00", "ends_at": "2026-04-07T14:00:00", "status": "confirmed", "recurring": "none"}}'
```

---

### BR3 – Solo días hábiles 9:00–18:00

```bash
# Sábado 2026-04-11 → 422
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 5, "room_id": 1, "starts_at": "2026-04-11T10:00:00", "ends_at": "2026-04-11T11:00:00", "status": "confirmed", "recurring": "none"}}'

# Fuera de horario (ends_at 19:00) → 422
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 5, "room_id": 1, "starts_at": "2026-04-07T17:00:00", "ends_at": "2026-04-07T19:00:00", "status": "confirmed", "recurring": "none"}}'
```

---

### BR4 – Restricción de capacidad por usuario

Diego (`max_capacity_allowed: 4`) no puede reservar Sala Roja (capacidad: 12):

```bash
# Consulta IDs reales primero
curl http://localhost:3000/api/v1/users
curl http://localhost:3000/api/v1/rooms

# Diego intenta reservar Sala Roja → 422
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 6, "room_id": 3, "starts_at": "2026-04-07T10:00:00", "ends_at": "2026-04-07T11:00:00", "status": "confirmed", "recurring": "none"}}'

# Admin puede reservar cualquier sala sin restricción
curl -X POST http://localhost:3000/api/v1/reservations \
  -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 1, "room_id": 3, "starts_at": "2026-04-07T10:00:00", "ends_at": "2026-04-07T11:00:00", "status": "confirmed", "recurring": "none"}}'
```

---

### BR5 – Límite de 3 reservaciones activas (usuarios regulares)

```bash
# Crea 3 reservaciones para Carlos (user_id: 2)
curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 2, "room_id": 1, "starts_at": "2026-04-07T09:00:00", "ends_at": "2026-04-07T10:00:00", "status": "confirmed", "recurring": "none"}}'

curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 2, "room_id": 2, "starts_at": "2026-04-08T09:00:00", "ends_at": "2026-04-08T10:00:00", "status": "confirmed", "recurring": "none"}}'

curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 2, "room_id": 3, "starts_at": "2026-04-09T09:00:00", "ends_at": "2026-04-09T10:00:00", "status": "confirmed", "recurring": "none"}}'

# Cuarta reservación → 422
curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 2, "room_id": 4, "starts_at": "2026-04-10T09:00:00", "ends_at": "2026-04-10T10:00:00", "status": "confirmed", "recurring": "none"}}'
```

El admin (user_id: 1) no tiene límite.

---

### BR6 – Cancelación con más de 60 minutos de anticipación

```bash
# Cancela una reservación futura (más de 60 min) → 200
curl -X PATCH http://localhost:3000/api/v1/reservations/1/cancel

# Intentar cancelar una ya cancelada → 422
curl -X PATCH http://localhost:3000/api/v1/reservations/1/cancel
```

---

### BR7 – Recurrentes: todo o nada

```bash
# 1. Bloquea el miércoles 2026-04-08 en Sala Azul (room_id: 1)
curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{"reservation": {"user_id": 1, "room_id": 1, "starts_at": "2026-04-08T10:00:00", "ends_at": "2026-04-08T11:00:00", "status": "confirmed", "recurring": "none"}}'

# 2. Intenta crear recurrente diario Lun–Vie en la misma sala
#    Falla porque el miércoles ya está ocupado → 422 y NO se crea ninguna
curl -X POST http://localhost:3000/api/v1/reservations -H "Content-Type: application/json" \
  -d '{
    "reservation": {
      "user_id": 1, "room_id": 1,
      "starts_at":       "2026-04-07T10:00:00",
      "ends_at":         "2026-04-07T11:00:00",
      "status":          "confirmed",
      "recurring":       "daily",
      "recurring_until": "2026-04-11"
    }
  }'

# 3. Verifica que no se crearon reservaciones
curl "http://localhost:3000/api/v1/reservations?room_id=1&future=true"
```

---

## Formato de errores

```json
// 422 Unprocessable Content
{ "errors": ["Occurrence 1: Room is already booked for this time period"] }

// 403 Forbidden
{ "error": "Forbidden: admin access required" }

// 404 Not Found
{ "error": "Reservation not found" }
```
