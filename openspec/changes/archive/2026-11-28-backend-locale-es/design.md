## Context

- El backend (Rails 8.1, API-only) corre con el locale por defecto `:en`. Solo hay `en.yml` (placeholder), `devise.en.yml`, `doorkeeper.en.yml` y `appointments.en.yml`. Este último vino del fix 2c98255 y tiene textos en español bajo `en:`.
- Los controllers `Api::V1` mezclan idiomas. Los más nuevos (budgets, suppliers, product_imports, auth, installment_plans) responden en español; los más viejos (appointments, customers, vehicles, products, services, service_records) responden en inglés.
- El frontend muestra `errors` (via `parseApiError`) y `message` en toasts y estados de error, y no compara contra esos textos.
- No hay `I18n.t` ni `I18n.l` en `app/`. Las fechas de los mensajes de WhatsApp usan `strftime`.
- *Corrección durante el apply:* sí hay `number_to_currency` en `ServiceRecord#formatted_total_amount` y en las stats de `service_records_controller`. Con `:es`, rails-i18n daba "150,50 $"; se fijó `format: "%u%n"` para mantener "$150,50".
- *Agregado en el review:* los meses del dashboard (`DashboardStatsService`) pasan de `strftime("%b")` ("Nov") a `I18n.l(month, format: "%b")` ("nov").

## Goals / Non-Goals

**Goals:**
- Que todo mensaje de la API que puede llegar al usuario salga en español: validaciones, éxito, error y no encontrado.
- Que cualquier modelo nuevo herede los mensajes en español sin configuración extra, salvo agregar los nombres de sus atributos.

**Non-Goals:**
- Soportar varios idiomas o elegir idioma por request.
- Cambiar la estructura del JSON de respuesta.
- Traducir vistas o mails de Devise (la app no los usa).

## Decisions

1. **`default_locale = :es` + gema `rails-i18n`**
   - `config.i18n.available_locales = %i[es en]`, `config.i18n.default_locale = :es` y `config.i18n.fallbacks = [:en]` en `config/application.rb`.
   - `rails-i18n` trae las traducciones estándar de ActiveModel, fechas y números para `es`.
   - Con el fallback, una clave que solo existe en `en` (Devise, Doorkeeper) no devuelve "translation missing".
   - Se quita el `config.i18n.fallbacks = true` de `production.rb` para que no pise la config de `application.rb`.
   - *Alternativa descartada:* un `es.yml` escrito a mano con las claves de `errors.messages`. Es más mantenimiento y queda incompleto (fechas, números, `activemodel`).

2. **Nombres de modelos y atributos en `config/locales/models.es.yml`**
   - Un solo archivo con `activerecord.models.*` y `activerecord.attributes.<modelo>.*` para los atributos con validaciones y las asociaciones `belongs_to` de cada modelo.
   - Los atributos van sin artículo ("Nombre", "Patente", "Cliente") para que la frase lea "Nombre no puede estar en blanco", como en las traducciones de `rails-i18n`.
   - *Excepción:* los mensajes custom de turnos del fix 2c98255 ya usan artículo ("La fecha del turno debe ser futura"). Se mueven tal cual a `appointments.es.yml` (raíz `es:`) para no cambiar textos recién deployados. Las claves de `appointment` en `models.es.yml` no deben pisarlas: los atributos de turnos se definen solo en `appointments.es.yml`.
   - *Alternativa descartada:* un archivo por modelo. Son 19 archivos chicos para pocas líneas cada uno.

3. **Strings de los controllers: literales en español, sin `I18n.t`**
   - Los controllers ya en español usan literales ("Presupuesto no encontrado").
   - Con un solo idioma, pasar a claves agrega indirección sin beneficio. Se reemplaza cada literal en inglés por su equivalente en español, con el mismo tono que los existentes ("Cliente creado exitosamente", "Cliente no encontrado", "No se puede eliminar un cliente con vehículos asociados").
   - *Alternativa descartada:* `I18n.t("api.customers.created")`. Tiene sentido si algún día hay multi-idioma, que está fuera de alcance.

4. **Mensajes custom de validación en modelos**
   - Los que están en inglés (`vehicle.rb` `message: "invalid format"`) pasan a español como literal o clave i18n del modelo, según el patrón vecino.
   - Los que ya están en español no se tocan.

5. **Specs**
   - Se actualizan las aserciones de texto en inglés.
   - Se suman request specs que verifican el texto en español en los caminos representativos: validación (422), no encontrado (404) y transición inválida de turno (confirmar, completar, cancelar).

## Risks / Trade-offs

- [Algún atributo queda sin traducir y sale "Plate no puede estar en blanco"] → El apply recorre las validaciones de cada modelo y agrega sus atributos. Un spec recorre los modelos y sus validadores y verifica que cada atributo validado tenga traducción en `:es`.
- [`rails-i18n` cambia formatos de fecha o número en algún lugar inesperado] → No hay `I18n.l` ni `number_to_*` en `app/`. Las respuestas JSON serializan fechas en ISO, sin depender del locale.
- [Devise devuelve un mensaje en inglés en algún flujo] → La auth es custom y ya está en español. Si aparece uno, el fallback evita el "translation missing" y queda como Pendiente.
- [El texto de `message` cambia para consumidores externos (N8N/agente)] → Se verifica con grep en `agent/` que nada compare contra esos textos.

## Migration Plan

- Sin migraciones de DB.
- El deploy agrega una gema: `bundle install` en el build de Railway, automático.
- Rollback: revertir el commit.
