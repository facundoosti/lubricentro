# Fix: alertas al crear un turno en español

## Lectura rápida
Al crear un turno con fecha pasada (o sin cliente/vehículo/fecha) el toast mostraba el detalle en inglés ("Scheduled at must be in the future"). Ahora los errores de validación de `Appointment` salen en español.

## Error
- Síntoma: toast "Error al crear el turno" con la descripción en inglés.
- Causa: el frontend muestra `errors.full_messages` del backend (`frontend/src/services/notificationService.js:84`); `Appointment` usa el mensaje hardcodeado "must be in the future" (`backend/app/models/appointment.rb:86`) y los mensajes por defecto de Rails en inglés (locale `en`, sin traducciones).
- Origen: pedido del usuario.

## Plan
- [x] Test que reproduce
- [x] Fix mínimo
- [x] Tests + lint
- [x] Review (rails-reviewer: sin bloqueantes)
- [x] QA visual: N/A, no se tocó `frontend/`; el toast ya muestra `errors` tal cual (verificado vía API en dev)

## Solución
- `backend/config/locales/appointments.en.yml` (nuevo): nombres de atributos y mensajes de error de `Appointment` en español, solo bajo el scope `appointment`. La app corre con locale `:en`, por eso el yml es `en`.
- `backend/app/models/appointment.rb`: `errors.add(:scheduled_at, :in_past)` en lugar del string en inglés.
- Mensajes resultantes: "La fecha del turno debe ser futura", "El cliente es obligatorio", "El vehículo es obligatorio", "La fecha del turno es obligatoria", "El estado no es válido", "Las notas son demasiado largas (máximo 1000 caracteres)".

## Verificación
- `bundle exec rspec` (test DB): 1136 ejemplos, 0 fallos. Antes del fix, 4 fallos en los specs de turno.
- `rubocop` en los archivos tocados: sin ofensas.
- POST `/api/v1/appointments` en dev con fecha pasada → `["La fecha del turno debe ser futura"]`; sin datos → los 3 mensajes en español.

## Seguimiento
- Pasar la app a `default_locale = :es` con `rails-i18n`: traduciría de una vez todos los modelos y Devise. Si se hace, renombrar este yml a `appointments.es.yml`.
- El campo `message` de `appointments_controller` sigue en inglés ("Failed to create appointment", "Appointment cannot be confirmed", etc.). Hoy no se muestra al crear, porque el toast usa `errors`, pero sí podría verse en confirmar, completar o cancelar.
- Falta un spec para `notes` demasiado largas (interpolación de `%{count}`).
