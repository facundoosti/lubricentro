class Api::V1::ProductsController < ApplicationController
  before_action :set_product, only: [ :show, :update, :destroy ]

  def index
    @products = Product.includes(:image_attachment, :supplier, :category)
    @products = @products.search(params[:search]) if params[:search].present?
    @products = @products.by_supplier(params[:supplier_id]) if params[:supplier_id].present?
    @products = @products.by_brand(params[:brand]) if params[:brand].present?
    @products = @products.by_category(params[:category_id]) if params[:category_id].present?
    @products = @products.by_active(params[:active]) if params[:active].present?

    @pagy, @products = pagy(@products, items: safe_per_page(params[:per_page]))

    render_json(ProductSerializer.render_as_hash(@products, root: :products))
  end

  def show
    render_json(ProductSerializer.render_as_hash(@product))
  end

  def create
    @product = Product.new(product_params)
    if @product.save
      render_json(ProductSerializer.render_as_hash(@product), message: "Producto creado exitosamente", status: :created)
    else
      render_json({}, message: "Error al crear el producto", errors: @product.errors.full_messages, status: :unprocessable_content)
    end
  end

  def update
    if @product.update(product_params)
      render_json(ProductSerializer.render_as_hash(@product), message: "Producto actualizado exitosamente")
    else
      render_json({}, message: "Error al actualizar el producto", errors: @product.errors.full_messages, status: :unprocessable_content)
    end
  end

  def destroy
    @product.destroy
    render_json({}, message: "Producto eliminado exitosamente")
  end

  def brands
    brands = Product.where.not(brand: [ nil, "" ]).distinct.pluck(:brand).sort
    brands = brands.select { |b| b.downcase.include?(params[:search].downcase) } if params[:search].present?
    render_json({ brands: brands })
  end

  def import
    unless params[:file].present?
      render_json({}, message: "No se adjuntó ningún archivo", errors: [ "Se requiere un archivo Excel (.xlsx o .xls)" ], status: :unprocessable_content)
      return
    end

    uploaded = params[:file]
    ext = File.extname(uploaded.original_filename).downcase
    unless %w[.xlsx .xls].include?(ext)
      render_json({}, message: "Formato no soportado", errors: [ "Se requiere un archivo .xlsx o .xls" ], status: :unprocessable_content)
      return
    end

    job_id = SecureRandom.uuid
    # Ruta relativa a Rails.root: el worker puede correr en otro proceso/contenedor
    relative_path = File.join("tmp", "imports", "#{job_id}#{ext}")
    FileUtils.mkdir_p(Rails.root.join("tmp", "imports"))
    FileUtils.cp(uploaded.tempfile.path, Rails.root.join(relative_path))

    begin
      ProductImportStatus.publish(job_id, { type: "queued" })
      ProductImportJob.perform_later(relative_path, uploaded.original_filename, job_id)
    rescue StandardError => e
      Rails.logger.error("[ProductsController#import] no se pudo encolar #{job_id}: #{e.message}")
      FileUtils.rm_f(Rails.root.join(relative_path))
      render_json({}, message: "No se pudo iniciar la importación", errors: [ "Intentá de nuevo en unos minutos" ], status: :service_unavailable)
      return
    end

    render_json({ job_id: job_id }, message: "Importación iniciada", status: :accepted)
  end

  def import_status
    status = ProductImportStatus.read(params[:job_id])
    if status
      render_json({ import: status })
    else
      render_json({}, message: "Importación no encontrada", errors: [ "No hay una importación con ese id" ], status: :not_found)
    end
  end

  def import_template
    package = Axlsx::Package.new
    workbook = package.workbook

    workbook.add_worksheet(name: "Productos") do |sheet|
      header_style = workbook.styles.add_style(
        bg_color: "7C3AED",
        fg_color: "FFFFFF",
        b: true,
        alignment: { horizontal: :center }
      )

      sheet.add_row(
        [ "SKU", "Nombre *", "Descripción", "Precio Unitario *", "Unidad", "Marca", "Proveedor (nombre)", "Stock", "IVA (21 o 10,5)" ],
        style: header_style
      )
      sheet.add_row([ "PRD-EJEMPLO", "Aceite 5W-30", "Aceite de motor sintético", "5000.00", "litro", "Mobil", "Proveedor SA", "10", "21" ])

      sheet.column_widths 15, 30, 40, 18, 12, 20, 25, 10, 16
    end

    send_data package.to_stream.read,
              filename: "template_productos.xlsx",
              type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
              disposition: "attachment"
  end

  def bulk_price_preview
    products = filtered_products_for_bulk

    previews = products.map do |p|
      new_price = calculate_new_price(p.unit_price, params[:adjustment_type], params[:adjustment_value])
      {
        id: p.id,
        name: p.name,
        sku: p.sku,
        current_price: p.unit_price.to_s,
        new_price: new_price.round(2).to_s
      }
    end

    render_json({ previews: previews, total: previews.count }, message: "Vista previa generada")
  end

  def bulk_price_update
    products = filtered_products_for_bulk

    unless products.any?
      render_json({}, message: "No se encontraron productos con los criterios dados", errors: [ "Sin productos" ], status: :unprocessable_content)
      return
    end

    updated = 0
    products.each do |p|
      new_price = calculate_new_price(p.unit_price, params[:adjustment_type], params[:adjustment_value])
      p.update_column(:unit_price, new_price.round(2))
      updated += 1
    end

    render_json({ updated: updated }, message: "#{updated} producto(s) actualizados exitosamente")
  end

  # POST /api/v1/products/bulk_vat_update
  # Cambia solo la alícuota de IVA; no toca precios ni regenera embeddings.
  def bulk_vat_update
    iva_rate = parse_iva_rate(params[:iva_rate])
    unless iva_rate
      render_json({}, message: "Alícuota inválida", errors: [ "La alícuota debe ser 21 o 10,5" ], status: :unprocessable_content)
      return
    end

    unless bulk_target_given?
      render_json({}, message: "Indicá qué productos cambiar", errors: [ "Enviá product_ids, algún filtro o all=true" ], status: :unprocessable_content)
      return
    end

    products = filtered_products_for_bulk
    unless products.exists?
      render_json({}, message: "No se encontraron productos con los criterios dados", errors: [ "Sin productos" ], status: :unprocessable_content)
      return
    end

    updated = products.update_all(iva_rate: iva_rate, updated_at: Time.current)
    render_json({ updated: updated }, message: "Alícuota actualizada en #{updated} producto(s)")
  end

  private

  BULK_FILTER_KEYS = %i[product_ids supplier_id search brand category_id active].freeze

  # Evita cambiar todo el catálogo por un request sin criterios.
  def bulk_target_given?
    params[:all].to_s == "true" || BULK_FILTER_KEYS.any? { |key| params[key].present? }
  end

  def parse_iva_rate(value)
    return nil if value.blank?

    rate = BigDecimal(value.to_s.tr(",", ".").delete("%").strip)
    Product::IVA_RATES.include?(rate) ? rate : nil
  rescue ArgumentError
    nil
  end

  def set_product
    @product = Product.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_json({}, message: "Producto no encontrado", errors: [ "Producto no encontrado" ], status: :not_found)
  end

  def product_params
    params.require(:product).permit(:name, :sku, :description, :unit_price, :unit, :brand, :stock, :supplier_id, :category_id, :image, :iva_rate)
  end

  def filtered_products_for_bulk
    scope = Product.all
    if params[:product_ids].present?
      scope = scope.where(id: params[:product_ids])
    else
      scope = scope.by_supplier(params[:supplier_id]) if params[:supplier_id].present?
      scope = scope.search(params[:search]) if params[:search].present?
      scope = scope.by_brand(params[:brand]) if params[:brand].present?
      scope = scope.by_category(params[:category_id]) if params[:category_id].present?
      scope = scope.by_active(params[:active]) if params[:active].present?
    end
    scope
  end

  def calculate_new_price(current_price, adjustment_type, adjustment_value)
    value = adjustment_value.to_f
    case adjustment_type
    when "percentage"
      current_price * (1 + value / 100.0)
    when "fixed"
      current_price + value
    else
      current_price
    end
  end
end
