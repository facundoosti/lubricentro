require "rails_helper"

RSpec.describe "Nombres de atributos en español" do
  before(:all) { Rails.application.eager_load! }

  it "traduce cada atributo validado de cada modelo" do
    missing = ApplicationRecord.descendants.flat_map do |model|
      key = model.model_name.i18n_key
      model.validators.flat_map(&:attributes).uniq.reject do |attribute|
        I18n.exists?("activerecord.attributes.#{key}.#{attribute}", :es, fallback: false)
      end.map { |attribute| "#{key}.#{attribute}" }
    end

    expect(missing).to be_empty, "Faltan traducciones en :es para: #{missing.join(', ')}"
  end

  it "traduce cada asociación belongs_to de cada modelo" do
    missing = ApplicationRecord.descendants.flat_map do |model|
      key = model.model_name.i18n_key
      model.reflect_on_all_associations(:belongs_to).map(&:name).reject do |association|
        I18n.exists?("activerecord.attributes.#{key}.#{association}", :es, fallback: false)
      end.map { |association| "#{key}.#{association}" }
    end

    expect(missing).to be_empty, "Faltan traducciones en :es para: #{missing.join(', ')}"
  end

  it "traduce el nombre de cada modelo" do
    missing = ApplicationRecord.descendants.map { |model| model.model_name.i18n_key }.reject do |key|
      I18n.exists?("activerecord.models.#{key}", :es, fallback: false)
    end

    expect(missing).to be_empty, "Faltan nombres de modelo en :es para: #{missing.join(', ')}"
  end
end
