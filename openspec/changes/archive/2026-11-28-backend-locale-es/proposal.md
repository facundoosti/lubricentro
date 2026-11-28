## Why

La API devuelve mensajes en inglés que el frontend muestra tal cual en toasts y estados de error. Hay dos fuentes: los errores de validación por defecto de Rails ("can't be blank", "must exist", "has already been taken"), porque la app corre con locale `:en`, y unos 70 strings hardcodeados en los controllers ("Customer not found", "Appointment cannot be confirmed", "Failed to update service record"). El fix 2c98255 lo resolvió solo para turnos con un yml `en` con textos en español. Ahora hay que resolverlo para toda la app de una vez.

## What Changes

- Backend corre con `config.i18n.default_locale = :es` (`available_locales = [:es, :en]`, fallback a `:en`).
- Se agrega la gema `rails-i18n` para los mensajes de validación, fechas y números en español.
- Nombres de atributos en español (`activerecord.models` / `activerecord.attributes`) para los modelos con validaciones que el usuario puede disparar, así `full_messages` queda entero en español (p. ej. "Nombre no puede estar en blanco").
- `appointments.en.yml` (fix 2c98255) pasa a `appointments.es.yml` bajo `es:`, sin cambiar los textos.
- Se traducen a español todos los strings en inglés de `message` y `errors` en los controllers `Api::V1`: appointments, auth, budgets, customers, messages, products, service_records, services, supplier_phones, suppliers y vehicles. Cubre confirmar, completar y cancelar turnos, "X creado/actualizado/eliminado exitosamente", "X no encontrado", "Error al …" y las restricciones de borrado.
- Se traducen los mensajes de validación custom en inglés de los modelos (p. ej. `vehicle.rb` `message: "invalid format"`).
- Se ajustan los specs que esperan textos en inglés.
- **BREAKING (menor)**: cambia el texto de `message` y `errors` en las respuestas JSON. La estructura del contrato (`success`, `data`, `errors`, `message`) no cambia. El frontend no compara contra esos textos: solo los muestra o los loguea.

## Capabilities

### New Capabilities
- `idioma-api`: la API responde en español los mensajes visibles para el usuario (validaciones, éxito, error, no encontrado).

### Modified Capabilities
<!-- Ninguna: ningún spec existente fija textos en inglés. -->

## Impact

- **Apps**: solo backend. Frontend sin cambios: ya muestra lo que llega en `message` y `errors`.
- **Migraciones**: ninguna.
- **Dependencias**: nueva gema `rails-i18n` (compatible con Rails 8.1).
- **Código**: `backend/config/application.rb`, `backend/config/locales/*.es.yml` (nuevos), 11 controllers en `app/controllers/api/v1/`, modelos con mensajes custom en inglés, specs request/model que asertan textos.
- **Riesgo**: textos de Devise. La auth es custom con JWT y ya responde en español; los mensajes propios de Devise no se exponen en la API. El fallback a `:en` evita "translation missing".
- **No se ven afectados**: los textos del chatbot de WhatsApp (ya en español) y el formateo de fechas con `strftime`. No hay helpers `number_to_*` ni `I18n.l` en el backend.

## Fuera de alcance

- Frontend: sus textos ya están en español.
- Traducir mensajes de Devise que no se exponen en la API (vistas o mails de Devise, que la app no usa).
- Cambiar la estructura de las respuestas JSON o introducir códigos de error.
- Logs internos (`Rails.logger`) y `console.log` del frontend.
- Soportar varios idiomas o elegir idioma por request.
