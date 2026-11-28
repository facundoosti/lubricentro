require "rails_helper"

RSpec.describe "Locale de la API" do
  it "usa :es como locale por defecto" do
    expect(I18n.default_locale).to eq(:es)
    expect(I18n.available_locales).to contain_exactly(:es, :en)
  end

  it "resuelve en español los mensajes estándar de validación" do
    expect(I18n.t("errors.messages.blank")).to eq("no puede estar en blanco")
  end

  context "con una clave que solo existe en inglés" do
    after { I18n.backend.reload! }

    it "cae a :en" do
      I18n.backend.store_translations(:en, spec_only_en: { greeting: "Only in English" })

      expect(I18n.t("spec_only_en.greeting", locale: :es)).to eq("Only in English")
    end
  end
end
