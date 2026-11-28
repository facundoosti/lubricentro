class Api::V1::CustomersController < ApplicationController
  before_action :set_customer, only: [ :update, :destroy ]
  before_action :set_customer_with_vehicles, only: [ :show ]

  # GET /api/v1/customers
  def index
    @customers = Customer.includes(:avatar_attachment)
    @customers = @customers.by_search(params[:search]) if params[:search].present?
    @customers = @customers.by_phone(params[:phone]) if params[:phone].present?

    # Paginación con Pagy
    @pagy, @customers = pagy(@customers, items: safe_per_page(params[:per_page]))
    @serializer = CustomerSerializer.render_as_hash(@customers, root: :customers)
    render_json(@serializer)
  end

  # GET /api/v1/customers/:id
  def show
    @serializer = CustomerSerializer.render_as_hash(@customer, view: :with_vehicles)
    render_json(@serializer)
  end

  # POST /api/v1/customers
  def create
    @customer = Customer.new(customer_params)

    if @customer.save
      @serializer = CustomerSerializer.render_as_hash(@customer)
      render_json(@serializer, message: "Cliente creado exitosamente", status: :created)
    else
      render_json({ errors: @customer.errors.full_messages }, message: "Error al crear el cliente", status: :unprocessable_content)
    end
  end

  # PATCH/PUT /api/v1/customers/:id
  def update
    if @customer.update(customer_params)
      @serializer = CustomerSerializer.render_as_hash(@customer)
      render_json(@serializer, message: "Cliente actualizado exitosamente")
    else
      render_json({ errors: @customer.errors.full_messages }, message: "Error al actualizar el cliente", status: :unprocessable_content)
    end
  end

  # DELETE /api/v1/customers/:id
  def destroy
    # Verificar si tiene vehículos asociados
    if @customer.vehicles.exists?
      render_json({ errors: [ "No se puede eliminar un cliente con vehículos asociados" ] }, message: "Error al eliminar el cliente", status: :unprocessable_content)
      return
    end

    @customer.destroy
    render_json({}, message: "Cliente eliminado exitosamente")
  end

  private

  def set_customer
    @customer = Customer.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_json({ errors: [ "Cliente no encontrado" ] }, message: "Cliente no encontrado", status: :not_found)
  end

  def set_customer_with_vehicles
    @customer = Customer.includes(vehicles: :image_attachment).find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_json({ errors: [ "Cliente no encontrado" ] }, message: "Cliente no encontrado", status: :not_found)
  end

  def customer_params
    params.require(:customer).permit(:name, :phone, :email, :address, :cuit, :invoice_type, :avatar)
  end
end
