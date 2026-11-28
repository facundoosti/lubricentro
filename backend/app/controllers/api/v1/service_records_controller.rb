class Api::V1::ServiceRecordsController < ApplicationController
  before_action :set_service_record, only: [ :show, :update, :destroy ]

  # GET /api/v1/service_records
  def index
    @service_records = ServiceRecord.includes(:customer, :vehicle, :photos_attachments)
    @service_records = @service_records.by_customer(params[:customer_id]) if params[:customer_id].present?
    @service_records = @service_records.by_vehicle(params[:vehicle_id]) if params[:vehicle_id].present?
    @service_records = @service_records.by_date_range(params[:start_date], params[:end_date]) if params[:start_date].present? && params[:end_date].present?

    # Búsqueda por cliente o vehículo
    if params[:search].present?
      @service_records = @service_records.joins(:customer, :vehicle)
        .where("customers.name ILIKE ? OR vehicles.license_plate ILIKE ? OR vehicles.brand ILIKE ? OR vehicles.model ILIKE ?",
               "%#{params[:search]}%", "%#{params[:search]}%", "%#{params[:search]}%", "%#{params[:search]}%")
    end

    @service_records = @service_records.recent

    # Paginación con Pagy
    @pagy, @service_records = pagy(@service_records, items: safe_per_page(params[:per_page]))
    @serializer = ServiceRecordSerializer.render_as_hash(@service_records, view: :with_associations, root: :service_records)
    render_json(@serializer)
  end

  # GET /api/v1/service_records/:id
  def show
    @serializer = ServiceRecordSerializer.render_as_hash(@service_record, view: :with_details)
    render_json(@serializer)
  end

  # POST /api/v1/service_records
  def create
    if params[:customer_id].present?
      return render_json({ errors: [ "Cliente no encontrado" ] }, message: "Cliente no encontrado", status: :not_found) unless Customer.exists?(id: params[:customer_id])
    end

    if params[:vehicle_id].present?
      return render_json({ errors: [ "Vehículo no encontrado" ] }, message: "Vehículo no encontrado", status: :not_found) unless Vehicle.exists?(id: params[:vehicle_id])
    end

    @service_record = ServiceRecord.new(service_record_params)
    allow_budget_iva_rates(@service_record)

    if save_and_approve_budget(@service_record)
      complete_linked_appointment(@service_record)
      @serializer = ServiceRecordSerializer.render_as_hash(@service_record.reload, view: :with_details)
      render_json(@serializer, message: "Atención creada exitosamente", status: :created)
    else
      render_json({ errors: @service_record.errors.full_messages }, message: "Error al crear la atención", status: :unprocessable_content)
    end
  end

  # PATCH/PUT /api/v1/service_records/:id
  def update
    if @service_record.update(service_record_params)
      @serializer = ServiceRecordSerializer.render_as_hash(@service_record.reload, view: :with_details)
      render_json(@serializer, message: "Atención actualizada exitosamente")
    else
      render_json({ errors: @service_record.errors.full_messages }, message: "Error al actualizar la atención", status: :unprocessable_content)
    end
  rescue ActiveRecord::RecordNotFound
    # items_attributes con un id que no pertenece a esta atención
    render_json({ errors: [ "Ítem de la atención no encontrado" ] }, message: "Ítem de la atención no encontrado", status: :not_found)
  end

  # DELETE /api/v1/service_records/:id
  def destroy
    @service_record.destroy
    render_json({}, message: "Atención eliminada exitosamente")
  end

  # GET /api/v1/service_records/overdue
  def overdue
    @service_records = ServiceRecord.where("next_service_date < ?", Date.current).recent

    render json: {
      success: true,
      data: ServiceRecordSerializer.render_as_hash(@service_records, view: :summary),
      message: "Servicios vencidos obtenidos exitosamente"
    }
  end

  # GET /api/v1/service_records/upcoming
  def upcoming
    @service_records = ServiceRecord.where("next_service_date BETWEEN ? AND ?", Date.current, Date.current + 1.month).recent

    render json: {
      success: true,
      data: ServiceRecordSerializer.render_as_hash(@service_records, view: :summary),
      message: "Próximos servicios obtenidos exitosamente"
    }
  end

  # GET /api/v1/service_records/statistics
  def statistics
    total_records = ServiceRecord.count
    total_amount = ServiceRecord.sum(:total_amount)
    overdue_count = ServiceRecord.where("next_service_date < ?", Date.current).count
    upcoming_count = ServiceRecord.where("next_service_date BETWEEN ? AND ?", Date.current, Date.current + 1.month).count

    render json: {
      success: true,
      data: {
        total_records: total_records,
        total_amount: total_amount,
        formatted_total_amount: ActionController::Base.helpers.number_to_currency(total_amount, unit: "$", separator: ",", delimiter: ".", format: "%u%n"),
        overdue_count: overdue_count,
        upcoming_count: upcoming_count
      },
      message: "Estadísticas obtenidas exitosamente"
    }
  end

  private

  def set_service_record
    @service_record = ServiceRecord.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_json({ errors: [ "Atención no encontrada" ] }, message: "Atención no encontrada", status: :not_found)
  end

  # Ítems copiados del presupuesto de origen: conservan su alícuota aunque sea un % anterior.
  def allow_budget_iva_rates(record)
    return if record.budget.nil?

    budget_rates = record.budget.items.filter_map(&:iva_rate)
    record.items.each do |item|
      item.legacy_iva_rate_ok = true if item.iva_rate.present? && budget_rates.include?(item.iva_rate)
    end
  end

  # La atención y el paso del presupuesto de origen a "Aprobado" se guardan juntos o nada.
  def save_and_approve_budget(record)
    ServiceRecord.transaction do
      record.save!
      record.budget&.update!(status: "approved")
    end
    true
  rescue ActiveRecord::RecordInvalid => e
    record.errors.add(:budget, e.record.errors.full_messages.to_sentence) unless e.record == record
    false
  end

  def complete_linked_appointment(record)
    return unless record.appointment_id.present?
    appointment = record.appointment
    appointment.update(status: "completed") if appointment&.can_be_completed?
  end

  # budget_id solo al crear: el presupuesto de origen no se cambia después.
  def service_record_params
    params.require(:service_record).permit(
      :service_date, :notes, :mileage, :next_service_date,
      :customer_id, :vehicle_id, :appointment_id,
      *(action_name == "create" ? [ :budget_id ] : []),
      photos: [],
      items_attributes: [ :id, :position, :description, :quantity, :unit_price, :iva_rate, :margin_percentage, :product_id, :service_id, :_destroy ]
    )
  end
end
