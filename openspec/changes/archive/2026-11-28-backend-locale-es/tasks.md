## 1. Backend — Configuración de locale

- [x] 1.1 Agregar la gema `rails-i18n` al Gemfile (compatible con Rails 8.1) y correr `bundle install`
- [x] 1.2 En `config/application.rb`: `available_locales = %i[es en]`, `default_locale = :es`, `fallbacks = [:en]`. Quitar `config.i18n.fallbacks = true` de `config/environments/production.rb`. Spec (`spec/i18n/locale_spec.rb`): `I18n.default_locale == :es` y una clave solo-`en` resuelve con fallback
- [x] 1.3 Mover `config/locales/appointments.en.yml` a `appointments.es.yml` (raíz `es:`, mismos textos). Los specs de turnos existentes siguen verdes

## 2. Backend — Nombres de modelos y atributos

- [x] 2.1 Crear `config/locales/models.es.yml` con `activerecord.models` y `activerecord.attributes` de todos los modelos salvo `appointment` (ya cubierto): atributos con validadores y asociaciones `belongs_to`, sin artículo ("Nombre", "Patente", "Cliente")
- [x] 2.2 Spec (`spec/i18n/model_attributes_spec.rb`): recorre los modelos de `ApplicationRecord` y sus validadores y verifica que cada atributo validado tenga `activerecord.attributes.<modelo>.<attr>` en `:es`
- [x] 2.3 Traducir los mensajes custom de validación en inglés de los modelos (`vehicle.rb` `"invalid format"` y los que aparezcan). Ajustar los model specs afectados

## 3. Backend — Mensajes de controllers

- [x] 3.1 `appointments_controller.rb`: traducir todos los `message` y `errors` ("Turno creado exitosamente", "Turno no encontrado", "El turno no se puede confirmar|completar|cancelar", "Error al crear el turno", …). Request specs: 404, confirmar, completar y cancelar inválidos en español
- [x] 3.2 `customers_controller.rb` y `vehicles_controller.rb`: traducir `message` y `errors` (incluye borrado bloqueado y "Invalid plate"/"Plate must be at least 6 characters"/"Vehicle found"/"Lookup failed"). Request specs: 404 y borrado bloqueado en español
- [x] 3.3 `products_controller.rb` y `services_controller.rb`: traducir `message` y `errors`. Request spec: creación exitosa en español
- [x] 3.4 `service_records_controller.rb`: traducir `message` y `errors` (incluye "Service record item not found" y "Overdue/Upcoming … retrieved successfully"). Ajustar request specs
- [x] 3.5 `auth`, `budgets`, `messages`, `supplier_phones` y `suppliers` controllers: traducir los literales en inglés que queden. Grep final sin strings en inglés en `message:` y `errors:` de `app/controllers/api/v1`

## 4. Backend — Specs y cierre

- [x] 4.1 Actualizar los specs que asertan mensajes default en inglés ("can't be blank", "is invalid", "has already been taken", "is too short", "doesn't match", "must be greater than", etc.)
- [x] 4.2 Request spec de validación en español: `POST /api/v1/customers` sin nombre → "Nombre no puede estar en blanco"
- [x] 4.3 Verificar que `agent/` y `frontend/src` no comparen contra textos en inglés de la API (solo lectura; anotar hallazgos)
- [x] 4.4 Correr `bundle exec rspec` completo y `bundle exec rubocop`: todo verde
