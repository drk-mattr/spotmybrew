require "test_helper"
require "aws-sdk-s3"

class UploadsTest < ActionDispatch::IntegrationTest
  PARAMS = { blob: { filename: "a.jpg", byte_size: 1000, checksum: "1B2M2Y8AsgTpgAmY7PhCfg==", content_type: "image/jpeg" } }.freeze

  setup do
    @headers = sign_in(create_user)
    PhotoStorage.warned = false
  end

  def with_r2(env)
    old_service = Rails.configuration.active_storage.service
    old_env = PhotoStorage::REQUIRED_ENV.to_h { [ _1, ENV[_1] ] }
    Rails.configuration.active_storage.service = :r2
    PhotoStorage::REQUIRED_ENV.each { ENV[_1] = env[_1] }
    yield
  ensure
    Rails.configuration.active_storage.service = old_service
    old_env.each { |k, v| ENV[k] = v }
  end

  def assert_unavailable
    assert_response :service_unavailable
    assert_equal "uploads_unavailable", response.parsed_body["code"]
    assert_equal PhotoStorage.error_message, response.parsed_body["error"]
  end

  test "con el almacenamiento configurado regresa la subida directa" do
    post "/v1/uploads", params: PARAMS, headers: @headers, as: :json
    assert_response :created
    assert response.parsed_body["signed_id"].present?
  end

  test "videos MP4/MOV hasta 50 MB (para stories y mensajes); fotos hasta 10 MB" do
    video = ->(type, size) { { blob: PARAMS[:blob].merge(filename: "v.mp4", content_type: type, byte_size: size) } }
    post "/v1/uploads", params: video.("video/mp4", 50.megabytes), headers: @headers, as: :json
    assert_response :created
    post "/v1/uploads", params: video.("video/quicktime", 1000), headers: @headers, as: :json
    assert_response :created
    post "/v1/uploads", params: video.("video/mp4", 50.megabytes + 1), headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/uploads", params: video.("image/jpeg", 11.megabytes), headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/uploads", params: video.("video/webm", 1000), headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "un video no sirve como foto de calificación ni de perfil" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("v"), filename: "v.mp4", content_type: "video/mp4")
    patch "/v1/me", params: { avatar: blob.signed_id }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "503 claro si faltan las credenciales de R2, y avisa en el log una sola vez" do
    log = StringIO.new
    old_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)
    with_r2("R2_ENDPOINT" => "https://x.r2.cloudflarestorage.com", "R2_ACCESS_KEY_ID" => "", "R2_SECRET_ACCESS_KEY" => nil) do
      2.times do
        post "/v1/uploads", params: PARAMS, headers: @headers, as: :json
        assert_unavailable
      end
    end
    assert_equal 1, log.string.scan("[uploads] Las fotos no están disponibles").size
    assert_includes log.string, "R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY"
  ensure
    Rails.logger = old_logger
  end

  test "503 si el SDK de AWS falla al firmar; otros errores no se esconden" do
    ActiveStorage::Blob.singleton_class.alias_method :original_create_before_direct_upload!, :create_before_direct_upload!
    ActiveStorage::Blob.define_singleton_method(:create_before_direct_upload!) { |**| raise Aws::Errors::MissingCredentialsError }
    begin
      post "/v1/uploads", params: PARAMS, headers: @headers, as: :json
    ensure
      ActiveStorage::Blob.singleton_class.alias_method :create_before_direct_upload!, :original_create_before_direct_upload!
      ActiveStorage::Blob.singleton_class.remove_method :original_create_before_direct_upload!
    end
    assert_unavailable

    post "/v1/uploads", params: { nada: 1 }, headers: @headers, as: :json
    assert_response :bad_request
  end

  test "nunca busca credenciales en el instance profile" do
    assert_equal "true", ENV["AWS_EC2_METADATA_DISABLED"]
    r2 = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/storage.yml"))["r2"]
    assert_equal 0, r2["instance_profile_credentials_retries"]
    options = r2.except("service", "bucket").symbolize_keys.merge(endpoint: "https://x.r2.cloudflarestorage.com", access_key_id: "k", secret_access_key: "s")
    assert Aws::S3::Client.new(**options)
  end
end
