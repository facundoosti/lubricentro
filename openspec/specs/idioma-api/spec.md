# idioma-api Specification

## Purpose
La API responde en español los mensajes visibles para el usuario: validaciones, éxito, error y no encontrado.
## Requirements
### Requirement: Locale por defecto en español
El backend SHALL usar `:es` como locale por defecto y `:en` como fallback, de modo que los mensajes estándar de validación de ActiveModel salgan en español.

#### Scenario: Validación de presencia en español
- **GIVEN** un usuario autenticado
- **WHEN** hace `POST /api/v1/customers` sin `name`
- **THEN** la respuesta es 422 y `errors` incluye "Nombre no puede estar en blanco"

#### Scenario: Asociación obligatoria en español
- **GIVEN** un usuario autenticado
- **WHEN** hace `POST /api/v1/vehicles` sin `customer_id`
- **THEN** la respuesta es 422 y `errors` incluye un mensaje en español que nombra al cliente (p. ej. "Cliente debe existir")

#### Scenario: Clave sin traducción en español
- **GIVEN** una clave de traducción que solo existe en `en`
- **WHEN** se la resuelve con locale `:es`
- **THEN** devuelve el texto de `en` y no "translation missing"

### Requirement: Nombres de atributos en español
Todo atributo o asociación con validaciones en los modelos de `app/models` SHALL tener nombre en español en `activerecord.attributes`, para que `errors.full_messages` no contenga nombres de atributos en inglés.

#### Scenario: Todos los atributos validados están traducidos
- **GIVEN** cada modelo de `ApplicationRecord` y cada atributo con validadores
- **WHEN** se busca `activerecord.attributes.<modelo>.<atributo>` con locale `:es`
- **THEN** la traducción existe

#### Scenario: Mensajes de turnos del fix previo intactos
- **GIVEN** un usuario autenticado
- **WHEN** hace `POST /api/v1/appointments` con `scheduled_at` en el pasado
- **THEN** la respuesta es 422 y `errors` incluye "La fecha del turno debe ser futura"

### Requirement: Mensajes de la API en español
Los campos `message` y `errors` de las respuestas de los controllers `Api::V1` SHALL estar en español, sin cambiar la estructura de la respuesta (`success`, `data`, `errors`, `message`).

#### Scenario: Recurso no encontrado
- **GIVEN** un usuario autenticado
- **WHEN** hace `GET /api/v1/customers/<id inexistente>`
- **THEN** la respuesta es 404 y `message` es "Cliente no encontrado"

#### Scenario: Creación exitosa
- **GIVEN** un usuario autenticado y atributos válidos
- **WHEN** hace `POST /api/v1/products`
- **THEN** la respuesta es 201 y `message` está en español (p. ej. "Producto creado exitosamente")

#### Scenario: Confirmar un turno que no se puede confirmar
- **GIVEN** un turno ya completado
- **WHEN** se hace `PATCH /api/v1/appointments/:id/confirm`
- **THEN** la respuesta es 422 y `errors` incluye "El turno no se puede confirmar"

#### Scenario: Completar un turno que no se puede completar
- **GIVEN** un turno cancelado
- **WHEN** se hace `PATCH /api/v1/appointments/:id/complete`
- **THEN** la respuesta es 422 y `errors` incluye "El turno no se puede completar"

#### Scenario: Cancelar un turno que no se puede cancelar
- **GIVEN** un turno completado
- **WHEN** se hace `PATCH /api/v1/appointments/:id/cancel`
- **THEN** la respuesta es 422 y `errors` incluye "El turno no se puede cancelar"

#### Scenario: Borrado bloqueado por asociaciones
- **GIVEN** un cliente con vehículos asociados
- **WHEN** se hace `DELETE /api/v1/customers/:id`
- **THEN** la respuesta es de error y `errors` está en español (p. ej. "No se puede eliminar un cliente con vehículos asociados")

#### Scenario: Sin strings en inglés en los controllers
- **GIVEN** los controllers de `app/controllers/api/v1`
- **WHEN** se revisan los literales asignados a `message:` y `errors:`
- **THEN** ninguno está en inglés

