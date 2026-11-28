class Api::V1::AppointmentsController < ApplicationController
  before_action :set_appointment, only: [ :show, :update, :destroy, :confirm, :complete, :cancel ]

  # GET /api/v1/appointments
  def index
    @appointments = Appointment.includes(:service_record, customer: :avatar_attachment, vehicle: :image_attachment)

    # Filtros
    @appointments = @appointments.by_customer(params[:customer_id]) if params[:customer_id].present?
    @appointments = @appointments.by_vehicle(params[:vehicle_id]) if params[:vehicle_id].present?
    @appointments = @appointments.where(status: params[:status]) if params[:status].present?

    # Filtro por rango de fechas
    if params[:start_date].present? && params[:end_date].present?
      @appointments = @appointments.by_date_range(
        Date.parse(params[:start_date]),
        Date.parse(params[:end_date])
      )
    elsif params[:month].present? && params[:year].present?
      # Filtro por mes y año específicos
      start_date = Date.new(params[:year].to_i, params[:month].to_i, 1)
      end_date = start_date.end_of_month
      @appointments = @appointments.by_date_range(start_date, end_date)
    else
      # Por defecto: mes actual
      start_date = Date.current.beginning_of_month
      end_date = Date.current.end_of_month
      @appointments = @appointments.by_date_range(start_date, end_date)
    end

    # Ordenamiento
    @appointments = @appointments.order(scheduled_at: :asc)

    # Paginación - máximo 140 items
    per_page = [ params[:per_page]&.to_i || 140, 140 ].min
    @pagy, @appointments = pagy(@appointments, items: per_page)

    render json: {
      success: true,
      data: AppointmentSerializer.render_as_hash(@appointments, view: :formatted),
      pagination: pagy_metadata(@pagy),
      message: "Turnos obtenidos exitosamente"
    }
  end

  # GET /api/v1/appointments/:id
  def show
    render json: {
      success: true,
      data: AppointmentSerializer.render_as_hash(@appointment, view: :with_details),
      message: "Turno obtenido exitosamente"
    }
  end

  # POST /api/v1/appointments
  def create
    @appointment = Appointment.new(appointment_params)

    if @appointment.save
      render json: {
        success: true,
        data: AppointmentSerializer.render_as_hash(@appointment, view: :formatted),
        message: "Turno creado exitosamente"
      }, status: :created
    else
      render json: {
        success: false,
        errors: @appointment.errors.full_messages,
        message: "Error al crear el turno"
      }, status: :unprocessable_content
    end
  end

  # PATCH/PUT /api/v1/appointments/:id
  def update
    if @appointment.update(appointment_params)
      render json: {
        success: true,
        data: AppointmentSerializer.render_as_hash(@appointment, view: :formatted),
        message: "Turno actualizado exitosamente"
      }
    else
      render json: {
        success: false,
        errors: @appointment.errors.full_messages,
        message: "Error al actualizar el turno"
      }, status: :unprocessable_content
    end
  end

  # DELETE /api/v1/appointments/:id
  def destroy
    if @appointment.destroy
      render json: {
        success: true,
        message: "Turno eliminado exitosamente"
      }
    else
      render json: {
        success: false,
        errors: @appointment.errors.full_messages,
        message: "Error al eliminar el turno"
      }, status: :unprocessable_content
    end
  end

  # GET /api/v1/appointments/upcoming
  def upcoming
    @appointments = Appointment.includes(:service_record, customer: :avatar_attachment, vehicle: :image_attachment).upcoming
    @pagy, @appointments = pagy(@appointments, items: params[:per_page] || 10)

    render json: {
      success: true,
      data: AppointmentSerializer.render_as_hash(@appointments, view: :formatted),
      pagination: pagy_metadata(@pagy),
      message: "Próximos turnos obtenidos exitosamente"
    }
  end

  # PATCH /api/v1/appointments/:id/confirm
  def confirm
    if @appointment.can_be_confirmed?
      @appointment.update(status: "confirmed")
      render json: {
        success: true,
        data: AppointmentSerializer.render_as_hash(@appointment, view: :formatted),
        message: "Turno confirmado exitosamente"
      }
    else
      render json: {
        success: false,
        errors: [ "El turno no se puede confirmar" ],
        message: "Error al confirmar el turno"
      }, status: :unprocessable_content
    end
  end

  # PATCH /api/v1/appointments/:id/complete
  def complete
    if @appointment.can_be_completed?
      @appointment.update(status: "completed")
      render json: {
        success: true,
        data: AppointmentSerializer.render_as_hash(@appointment, view: :formatted),
        message: "Turno completado exitosamente"
      }
    else
      render json: {
        success: false,
        errors: [ "El turno no se puede completar" ],
        message: "Error al completar el turno"
      }, status: :unprocessable_content
    end
  end

  # PATCH /api/v1/appointments/:id/cancel
  def cancel
    if @appointment.can_be_cancelled?
      @appointment.update(status: "cancelled")
      render json: {
        success: true,
        data: AppointmentSerializer.render_as_hash(@appointment, view: :formatted),
        message: "Turno cancelado exitosamente"
      }
    else
      render json: {
        success: false,
        errors: [ "El turno no se puede cancelar" ],
        message: "Error al cancelar el turno"
      }, status: :unprocessable_content
    end
  end

  private

  def set_appointment
    @appointment = Appointment.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render json: {
      success: false,
      errors: [ "Turno no encontrado" ],
      message: "Turno no encontrado"
    }, status: :not_found
  end

  def appointment_params
    params.require(:appointment).permit(:scheduled_at, :status, :notes, :customer_id, :vehicle_id)
  end
end
