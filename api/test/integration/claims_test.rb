require "test_helper"

class ClaimsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @admin = User.create!(email: "boss@example.com", username: "boss", admin: true)
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe
    @headers = sign_in(@rafa)
    @admin_headers = sign_in(@admin)
  end

  def claim!(headers = @headers, **params)
    post "/v1/cafes/#{@cafe.id}/claim", params: { role: "dueño", contact_phone: "664 123 4567", message: "Soy el dueño" }.merge(params), headers: headers, as: :json
  end

  test "reclamar pide sesión" do
    claim!({})
    assert_response :unauthorized
  end

  test "reclamar crea un claim pendiente; duplicado y lugar con dueño → 422" do
    claim!
    assert_response :created
    body = response.parsed_body
    assert_equal "pending", body["status"]
    assert_equal "dueño", body["role"]
    assert_equal "664 123 4567", body["contact_phone"]
    assert_equal @cafe.id, body.dig("cafe", "id")
    assert_equal "Tijuana", body.dig("cafe", "city_name")
    refute body.key?("user"), "el usuario solo sale para admin"

    claim!
    assert_response :unprocessable_entity
    assert_equal 1, CafeClaim.count

    claim!(role: "jefe")
    assert_response :unprocessable_entity

    @cafe.update!(owner: @ana)
    claim!(sign_in(create_user(email: "pepe@example.com", username: "pepe")))
    assert_response :unprocessable_entity
    assert_match "ya tiene dueño", response.parsed_body["error"]
  end

  test "avisa por correo solo si REPORTS_EMAIL está configurado" do
    old = ENV["REPORTS_EMAIL"]
    ENV["REPORTS_EMAIL"] = "mod@example.com"
    assert_enqueued_emails 1 do
      claim!
    end
  ensure
    ENV["REPORTS_EMAIL"] = old
  end

  test "la ficha trae claimed, owner, my_claim y can_edit" do
    get "/v1/cafes/#{@cafe.id}"
    body = response.parsed_body
    assert_equal false, body["claimed"]
    assert_nil body["owner"]
    refute body.key?("my_claim")
    refute body.key?("can_edit")

    get "/v1/cafes/#{@cafe.id}", headers: @headers
    assert_nil response.parsed_body["my_claim"]
    assert_equal false, response.parsed_body["can_edit"]

    claim!
    get "/v1/cafes/#{@cafe.id}", headers: @headers
    assert_equal "pending", response.parsed_body["my_claim"]

    get "/v1/cafes/#{@cafe.id}", headers: @admin_headers
    assert_equal true, response.parsed_body["can_edit"]
  end

  test "aprobar: queda como dueño, recibe aviso, se rechazan los demás pendientes" do
    claim!
    mine = CafeClaim.last
    claim!(sign_in(@ana), role: "gerente")
    theirs = CafeClaim.last

    get "/v1/admin/claims", headers: @admin_headers
    items = response.parsed_body["items"]
    assert_equal [ theirs.id, mine.id ], items.map { _1["id"] }
    assert_equal "rafa@example.com", items[1]["user"]["email"]

    post "/v1/admin/claims/#{mine.id}/approve", headers: @admin_headers, as: :json
    assert_response :success
    assert_equal "approved", response.parsed_body["status"]
    assert response.parsed_body["reviewed_at"]
    assert_equal @rafa, @cafe.reload.owner
    assert_equal @admin, mine.reload.reviewed_by
    assert_equal "rejected", theirs.reload.status
    assert_equal "approve_claim", AdminAction.last.action

    get "/v1/notifications", headers: @headers
    item = response.parsed_body["items"].first
    assert_equal "claim", item["kind"]
    assert_equal({ "type" => "cafe", "id" => @cafe.id, "slug" => @cafe.slug, "name" => "Tostador Norte", "kind" => "coffee", "status" => "approved" }, item["subject"])
    get "/v1/notifications", headers: sign_in(@ana)
    assert_equal "rejected", response.parsed_body["items"].first["subject"]["status"]

    get "/v1/cafes/#{@cafe.id}", headers: @headers
    body = response.parsed_body
    assert_equal true, body["claimed"]
    assert_equal "rafa", body["owner"]["username"]
    assert_equal "approved", body["my_claim"]
    assert_equal true, body["can_edit"]

    post "/v1/admin/claims/#{mine.id}/approve", headers: @admin_headers, as: :json
    assert_response :unprocessable_entity

    get "/v1/admin/claims?status=approved", headers: @admin_headers
    assert_equal [ mine.id ], response.parsed_body["items"].map { _1["id"] }
  end

  test "rechazar con motivo" do
    claim!
    claim = CafeClaim.last
    post "/v1/admin/claims/#{claim.id}/reject", params: { reason: "No pudimos verificar" }, headers: @admin_headers, as: :json
    assert_response :success
    assert_equal "rejected", response.parsed_body["status"]
    assert_equal "No pudimos verificar", response.parsed_body["reject_reason"]
    assert_nil @cafe.reload.owner_id
    assert_equal "reject_claim", AdminAction.last.action
    assert_equal "rejected", Notification.find_by!(recipient: @rafa, kind: "claim").subject.status

    get "/v1/cafes/#{@cafe.id}", headers: @headers
    assert_equal "rejected", response.parsed_body["my_claim"]
    claim!
    assert_response :created, "puede volver a intentarlo"
  end

  test "solo el dueño (o un admin) edita el lugar" do
    patch "/v1/cafes/#{@cafe.id}", params: { description: "Café de especialidad" }, headers: @headers, as: :json
    assert_response :forbidden

    @cafe.update!(owner: @rafa)
    patch "/v1/cafes/#{@cafe.id}", params: { name: "Tostador", description: " Café de especialidad ", website: "https://tostador.mx",
      instagram: "@tostador", phone: "664 000 0000", rating_avg: 5 }, headers: @headers, as: :json
    assert_response :success
    body = response.parsed_body
    assert_equal "Tostador", body["name"]
    assert_equal "Café de especialidad", body["description"]
    assert_equal "https://tostador.mx", body["website"]
    assert_equal "@tostador", body["instagram"]
    assert_equal "664 000 0000", body["phone"]
    assert_equal 0, AdminAction.count, "el dueño no queda en la bitácora de admin"

    patch "/v1/cafes/#{@cafe.id}", params: { description: "x" * 301 }, headers: @headers, as: :json
    assert_response :unprocessable_entity

    patch "/v1/cafes/#{@cafe.id}", params: { phone: "1" }, headers: sign_in(@ana), as: :json
    assert_response :forbidden

    patch "/v1/cafes/#{@cafe.id}", params: { phone: "2" }, headers: @admin_headers, as: :json
    assert_response :success
    assert_equal "update_cafe", AdminAction.last.action
  end

  test "el dueño no puede borrar calificaciones ajenas y sus check-ins salen como by_owner" do
    @cafe.update!(owner: @rafa)
    other = Checkin.create!(user: @ana, cafe: @cafe, rating: 2)
    Checkin.create!(user: @rafa, cafe: @cafe, rating: 5)
    delete "/v1/checkins/#{other.id}", headers: @headers
    assert_response :not_found

    get "/v1/cafes/#{@cafe.id}/checkins"
    assert_equal [ true, false ], response.parsed_body["items"].map { _1["by_owner"] }
  end
end
