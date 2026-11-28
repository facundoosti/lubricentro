require 'rails_helper'

RSpec.describe "Api::V1::Customers", type: :request do
  include ApiHelper
  let(:user) { create(:user) }
  let(:valid_attributes) { attributes_for(:customer) }
  let(:invalid_attributes) { attributes_for(:customer, name: '', phone: '', email: 'invalid_email', address: '') }

  describe 'GET /api/v1/customers' do
    context 'with basic response' do
      before do
        create_list(:customer, 3)
        get '/api/v1/customers', headers: auth_headers(user)
      end

      it 'returns successful response' do
        expect(response).to have_http_status(:ok)
      end

      it 'returns all customers' do
        expect(json_response[:data][:customers].length).to eq(3)
      end

      it 'follows API response pattern' do
        expect(json_response).to include(
          success: true,
          data: hash_including(:customers, :pagination)
        )
      end
    end

    context 'with pagy pagination' do
      let!(:customers) { create_list(:customer, 25) }

      context 'with default parameters' do
        before { get '/api/v1/customers', headers: auth_headers(user) }

        it 'returns paginated results' do
          data = json_response[:data]
          expect(data[:customers].size).to eq(20) # Default per_page
          expect(data[:pagination][:current_page]).to eq(1)
          expect(data[:pagination][:total_count]).to eq(25)
          expect(data[:pagination][:total_pages]).to eq(2)
        end

        it 'includes all pagination metadata' do
          pagination = json_response[:data][:pagination]
          expect(pagination).to include(
            :current_page, :per_page, :total_count, :total_pages,
            :prev_page, :next_page, :first_page, :last_page
          )
        end
      end

      context 'with custom per_page' do
        before { get '/api/v1/customers', params: { per_page: 10 }, headers: auth_headers(user) }

        it 'respects per_page parameter' do
          data = json_response[:data]
          expect(data[:customers].size).to eq(10)
          expect(data[:pagination][:per_page]).to eq(10)
          expect(data[:pagination][:total_pages]).to eq(3)
        end
      end

      context 'with page parameter' do
        before { get '/api/v1/customers', params: { page: 2, per_page: 10 }, headers: auth_headers(user) }

        it 'returns correct page' do
          data = json_response[:data]
          expect(data[:customers].size).to eq(10)
          expect(data[:pagination][:current_page]).to eq(2)
          expect(data[:pagination][:prev_page]).to eq(1)
          expect(data[:pagination][:next_page]).to eq(3)
        end
      end

      context 'when requesting page beyond total' do
        before { get '/api/v1/customers', params: { page: 10, per_page: 10 }, headers: auth_headers(user) }

        it 'returns successful response even with invalid page' do
          expect(response).to have_http_status(:ok)
        end

        it 'includes pagination metadata' do
          data = json_response[:data]
          expect(data[:pagination]).to include(
            :current_page, :per_page, :total_count, :total_pages
          )
        end
      end

      context 'with per_page exceeding max_items' do
        before { get '/api/v1/customers', params: { per_page: 150 }, headers: auth_headers(user) }

        it 'limits to max_items (100)' do
          data = json_response[:data]
          expect(data[:pagination][:per_page]).to eq(100)
        end
      end
    end

    context 'with search parameter' do
      let!(:searchable_customer) { create(:customer, name: 'Jane Smith') }
      let!(:other_customers) do
        [ 'Alice Brown', 'Bob Wilson', 'Charlie Davis' ].map { |n| create(:customer, name: n) }
      end

      before do
        get '/api/v1/customers', params: { search: 'Jane' }, headers: auth_headers(user)
      end

      it 'filters customers by name' do
        customer_names = json_response[:data][:customers].map { |c| c[:name] }
        expect(customer_names).to include('Jane Smith')
        expect(customer_names.length).to eq(1)
      end

      it 'includes pagination for search results' do
        pagination = json_response[:data][:pagination]
        expect(pagination[:total_count]).to eq(1)
      end
    end

    context 'with search by phone digits' do
      let!(:juan) { create(:customer, name: 'Juan Perez', phone: '11 5555-1234') }

      it 'finds the customer with another phone format' do
        get '/api/v1/customers', params: { search: '1155551234' }, headers: auth_headers(user)
        expect(json_response[:data][:customers].map { |c| c[:id] }).to include(juan.id)
      end
    end

    context 'with phone filter' do
      let!(:match) { create(:customer, phone: '1155551234') }
      let!(:other) { create(:customer, phone: '1155559999') }

      before do
        get '/api/v1/customers', params: { phone: '+54 9 11 5555-1234' }, headers: auth_headers(user)
      end

      it 'returns only the customer with the same phone' do
        expect(response).to have_http_status(:ok)
        expect(json_response[:data][:customers].map { |c| c[:id] }).to eq([ match.id ])
        expect(json_response[:data][:pagination][:total_count]).to eq(1)
      end
    end

    context 'without authentication' do
      before { get '/api/v1/customers' }

      it 'returns unauthorized' do
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'GET /api/v1/customers/:id' do
    let(:customer) { create(:customer_with_vehicles) }

    before do
      get "/api/v1/customers/#{customer.id}", headers: auth_headers(user)
    end

    it 'returns successful response' do
      expect(response).to have_http_status(:ok)
    end

    it 'returns customer with vehicles' do
      customer_data = json_response[:data]
      expect(customer_data).to include(
        :id, :name, :phone, :email, :address, :vehicles, :vehicles_count
      )
    end

    context 'when customer not found' do
      before do
        get '/api/v1/customers/999999', headers: auth_headers(user)
      end

      it 'returns not found error' do
        expect(response).to have_http_status(:not_found)
        expect(json_response[:success]).to be false
        expect(json_response[:errors]).to include('Cliente no encontrado')
        expect(json_response[:message]).to eq('Cliente no encontrado')
      end
    end
  end

  describe 'POST /api/v1/customers' do
    context 'with valid parameters' do
      it 'creates a new Customer' do
        expect {
          post '/api/v1/customers', params: { customer: valid_attributes }, headers: auth_headers(user)
        }.to change(Customer, :count).by(1)
      end

      it 'returns success response' do
        post '/api/v1/customers', params: { customer: valid_attributes }, headers: auth_headers(user)

        expect(response).to have_http_status(:created)
        expect(json_response[:success]).to be true
        expect(json_response[:message]).to eq('Cliente creado exitosamente')
        expect(json_response[:data][:name]).to eq(valid_attributes[:name])
      end
    end

    context 'with invalid parameters' do
      it 'does not create a new Customer' do
        expect {
          post '/api/v1/customers', params: { customer: invalid_attributes }, headers: auth_headers(user)
        }.not_to change(Customer, :count)
      end

      it 'returns error response' do
        post '/api/v1/customers', params: { customer: invalid_attributes }, headers: auth_headers(user)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response[:success]).to be false
        expect(json_response[:errors]).to be_present
      end

      it 'returns validation errors in Spanish' do
        post '/api/v1/customers', params: { customer: { phone: '1234' } }, headers: auth_headers(user)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response[:errors]).to include('Nombre no puede estar en blanco')
        expect(json_response[:message]).to eq('Error al crear el cliente')
      end
    end

    context 'without authentication' do
      it 'returns unauthorized' do
        post '/api/v1/customers', params: { customer: valid_attributes }
        expect(response).to have_http_status(:unauthorized)
      end
    end
  end

  describe 'POST /api/v1/customers without email' do
    before { create(:customer).tap { |c| c.update_column(:email, nil) } }

    it 'creates a second customer with blank email as null' do
      post '/api/v1/customers', params: { customer: { name: 'Sin Email', phone: '1155551234', email: '' } },
                                headers: auth_headers(user)
      expect(response).to have_http_status(:created)
      expect(Customer.where(email: nil).count).to eq(2)
    end
  end

  describe 'PATCH /api/v1/customers/:id' do
    let(:customer) { create(:customer) }
    let(:new_attributes) { { name: 'Updated Name', phone: '999-888-7777' } }

    context 'with valid parameters' do
      before do
        patch "/api/v1/customers/#{customer.id}", params: { customer: new_attributes }, headers: auth_headers(user)
      end

      it 'updates the customer' do
        customer.reload
        expect(customer.name).to eq('Updated Name')
        expect(customer.phone).to eq('999-888-7777')
      end

      it 'returns success response' do
        expect(response).to have_http_status(:ok)
        expect(json_response[:success]).to be true
        expect(json_response[:message]).to eq('Cliente actualizado exitosamente')
      end
    end

    context 'with invalid parameters' do
      before do
        patch "/api/v1/customers/#{customer.id}", params: { customer: invalid_attributes }, headers: auth_headers(user)
      end

      it 'returns error response' do
        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response[:success]).to be false
      end
    end
  end

  describe 'DELETE /api/v1/customers/:id' do
    let!(:customer) { create(:customer) }

    context 'when customer has no vehicles' do
      it 'destroys the customer' do
        expect {
          delete "/api/v1/customers/#{customer.id}", headers: auth_headers(user)
        }.to change(Customer, :count).by(-1)
      end

      it 'returns success response' do
        delete "/api/v1/customers/#{customer.id}", headers: auth_headers(user)

        expect(response).to have_http_status(:ok)
        expect(json_response[:success]).to be true
        expect(json_response[:message]).to eq('Cliente eliminado exitosamente')
      end
    end

    context 'when customer has vehicles' do
      let!(:customer_with_vehicles) { create(:customer_with_vehicles) }

      it 'does not destroy the customer' do
        expect {
          delete "/api/v1/customers/#{customer_with_vehicles.id}", headers: auth_headers(user)
        }.not_to change(Customer, :count)
      end

      it 'returns error response' do
        delete "/api/v1/customers/#{customer_with_vehicles.id}", headers: auth_headers(user)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json_response[:success]).to be false
        expect(json_response[:errors]).to include('No se puede eliminar un cliente con vehículos asociados')
        expect(json_response[:message]).to eq('Error al eliminar el cliente')
      end
    end

    context 'when customer not found' do
      before do
        delete '/api/v1/customers/999999', headers: auth_headers(user)
      end

      it 'returns not found error' do
        expect(response).to have_http_status(:not_found)
        expect(json_response[:success]).to be false
      end
    end
  end

  private

  def json_response
    JSON.parse(response.body, symbolize_names: true)
  end

  describe 'datos fiscales' do
    it 'guarda CUIT normalizado y tipo de factura' do
      post '/api/v1/customers', params: { customer: { name: 'Juan', cuit: '20284561234', invoice_type: 'B' } }, headers: auth_headers(user)

      expect(response).to have_http_status(:created)
      expect(json_response[:data]).to include(cuit: '20-28456123-4', invoice_type: 'B')
    end

    it 'responde 422 con CUIT inválido' do
      post '/api/v1/customers', params: { customer: { name: 'Juan', cuit: '123' } }, headers: auth_headers(user)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'responde 422 con tipo de factura inválido' do
      post '/api/v1/customers', params: { customer: { name: 'Juan', invoice_type: 'Z' } }, headers: auth_headers(user)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
