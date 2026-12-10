require "test_helper"

class SafetyTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4, note: "Rico")
    @headers = sign_in(@rafa)
  end

  def with_env(vars)
    old = vars.keys.to_h { [ _1, ENV[_1] ] }
    vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    old.each { |k, v| ENV[k] = v }
  end

  # Reportes

  test "reportar pide sesión" do
    post "/v1/reports", params: { target_type: "checkin", target_id: @checkin.id, reason: "spam" }, as: :json
    assert_response :unauthorized
  end

  test "reportar un check-in y un usuario" do
    post "/v1/reports", params: { target_type: "checkin", target_id: @checkin.id, reason: "ofensivo", details: " feo " }, headers: @headers, as: :json
    assert_response :created
    report = Report.last
    assert_equal @rafa, report.reporter
    assert_equal @checkin, report.target
    assert_equal "ofensivo", report.reason
    assert_equal "feo", report.details

    post "/v1/reports", params: { target_type: "user", target_id: "ana", reason: "spam" }, headers: @headers, as: :json
    assert_response :created
    assert_equal @ana, Report.last.target

    post "/v1/reports", params: { target_type: "user", target_id: @ana.id, reason: "otro" }, headers: @headers, as: :json
    assert_response :created
    assert_equal 2, Report.count, "el mismo reporte no se duplica"
  end

  test "valida motivo, tipo y que exista" do
    post "/v1/reports", params: { target_type: "checkin", target_id: @checkin.id, reason: "feo" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/reports", params: { target_type: "cafe", target_id: @cafe.id, reason: "spam" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/reports", params: { target_type: "checkin", target_id: 0, reason: "spam" }, headers: @headers, as: :json
    assert_response :not_found
    post "/v1/reports", params: { target_type: "user", target_id: "rafa", reason: "spam" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal 0, Report.count
  end

  test "avisa por correo solo si REPORTS_EMAIL está configurado" do
    with_env("REPORTS_EMAIL" => nil) do
      assert_no_enqueued_emails do
        post "/v1/reports", params: { target_type: "checkin", target_id: @checkin.id, reason: "spam" }, headers: @headers, as: :json
      end
    end

    with_env("REPORTS_EMAIL" => "moderacion@example.com") do
      assert_enqueued_emails 1 do
        post "/v1/reports", params: { target_type: "user", target_id: "ana", reason: "inapropiado" }, headers: @headers, as: :json
      end
    end
  end

  test "el correo trae el check-in, el motivo y el link" do
    report = Report.create!(reporter: @rafa, target: @checkin, reason: "ofensivo", details: "Insultos")
    with_env("REPORTS_EMAIL" => "moderacion@example.com") do
      mail = ReportMailer.created(report)
      assert_equal [ "moderacion@example.com" ], mail.to
      assert_includes mail.subject, "check-in ##{@checkin.id}"
      body = mail.body.encoded
      assert_includes body, "Check-in id: #{@checkin.id}"
      assert_includes body, "Motivo: ofensivo"
      assert_includes body, "Insultos"
      assert_includes body, "/cafeterias/#{@cafe.slug}"
    end
  end

  test "se rate-limitan los reportes" do
    users = 21.times.map { |i| create_user(email: "x#{i}@example.com", username: "xx#{i}") }
    users.each { post "/v1/reports", params: { target_type: "user", target_id: _1.username, reason: "spam" }, headers: @headers, as: :json }
    assert_response :too_many_requests
  end

  # Bloqueos

  test "bloquear corta los follows, oculta su contenido y marca blocked" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    luis = create_user(email: "luis@example.com", username: "luis")
    Follow.create!(follower: luis, followed: @rafa)
    Checkin.create!(user: luis, cafe: @cafe, rating: 3)

    post "/v1/users/ana/block", headers: @headers
    assert_response :created
    assert_equal true, response.parsed_body["blocked"]
    assert_equal false, response.parsed_body["following"]
    assert_equal 0, Follow.where(follower: [ @rafa, @ana ], followed: [ @rafa, @ana ]).count

    get "/v1/feed", params: { scope: "city" }, headers: @headers
    assert_equal [ "luis" ], response.parsed_body["items"].map { _1.dig("user", "username") }
    get "/v1/feed", params: { scope: "city" }
    assert_equal 2, response.parsed_body["items"].size, "sin sesión no se filtra"
    get "/v1/cafes/#{@cafe.id}/checkins", headers: @headers
    assert_equal [ "luis" ], response.parsed_body["items"].map { _1.dig("user", "username") }
    get "/v1/users/ana/checkins", headers: @headers
    assert_empty response.parsed_body["items"]
    get "/v1/users/ana", headers: @headers
    assert_equal true, response.parsed_body["blocked"]

    get "/v1/notifications", headers: @headers
    assert_equal [ "luis" ], response.parsed_body["items"].map { _1.dig("actor", "username") }
    assert_equal 1, response.parsed_body["unread_count"]
    get "/v1/me", headers: @headers
    assert_equal 1, response.parsed_body["unread_notifications"]
  end

  test "nadie puede seguir mientras haya bloqueo, y desbloquear lo permite de nuevo" do
    post "/v1/users/ana/block", headers: @headers
    post "/v1/users/rafa/follow", headers: sign_in(@ana)
    assert_response :unprocessable_entity
    post "/v1/users/ana/follow", headers: @headers
    assert_response :unprocessable_entity

    delete "/v1/users/ana/block", headers: @headers
    assert_response :ok
    assert_equal false, response.parsed_body["blocked"]
    post "/v1/users/rafa/follow", headers: sign_in(@ana)
    assert_response :created
    get "/v1/users/ana/checkins", headers: @headers
    assert_equal 1, response.parsed_body["items"].size
  end

  test "bloquear es idempotente, no a uno mismo y pide sesión" do
    post "/v1/users/ana/block"
    assert_response :unauthorized
    2.times { post "/v1/users/ana/block", headers: @headers }
    assert_equal 1, Block.count
    post "/v1/users/rafa/block", headers: @headers
    assert_response :unprocessable_entity
  end

  test "blocked solo aparece con sesión y no en mi propio perfil" do
    get "/v1/users/ana"
    refute response.parsed_body.key?("blocked")
    get "/v1/users/rafa", headers: @headers
    refute response.parsed_body.key?("blocked")
    get "/v1/users/ana", headers: @headers
    assert_equal false, response.parsed_body["blocked"]
  end

  test "borrar la cuenta borra sus reportes y bloqueos" do
    Report.create!(reporter: @rafa, target: @checkin, reason: "spam")
    Report.create!(reporter: @ana, target: @rafa, reason: "spam")
    Block.create!(blocker: @ana, blocked: @rafa)
    delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: @headers, as: :json
    assert_response :no_content
    assert_equal 0, Report.count
    assert_equal 0, Block.count
  end
end
