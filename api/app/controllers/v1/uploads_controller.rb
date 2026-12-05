module V1
  # Prepara una subida directa a R2. El cliente hace PUT del archivo a `direct_upload.url`
  # con `direct_upload.headers`, y después manda `signed_id` en el check-in o en el avatar.
  class UploadsController < ApplicationController
    # POST /v1/uploads { filename, byte_size, checksum (MD5 base64), content_type }
    # Fotos JPG/PNG/WEBP/HEIC ≤ 10 MB; videos MP4/MOV ≤ 50 MB (solo los aceptan stories y mensajes).
    # 503 { error, code: "uploads_unavailable" } si R2 no está configurado o falla la firma.
    def create
      return uploads_unavailable unless PhotoStorage.available?

      attrs = params.require(:blob).permit(:filename, :byte_size, :checksum, :content_type)

      unless allowed?(attrs[:content_type], attrs[:byte_size].to_i)
        return render json: { error: I18n.t("api.upload_types") }, status: :unprocessable_entity
      end

      blob = ActiveStorage::Blob.create_before_direct_upload!(
        filename: attrs[:filename], byte_size: attrs[:byte_size].to_i,
        checksum: attrs[:checksum], content_type: attrs[:content_type]
      )

      render json: {
        signed_id: blob.signed_id,
        direct_upload: { url: blob.service_url_for_direct_upload, headers: blob.service_headers_for_direct_upload }
      }, status: :created
    rescue StandardError => e
      raise unless PhotoStorage.storage_error?(e)

      PhotoStorage.warn_once("#{e.class}: #{e.message}")
      uploads_unavailable
    end

    private
      def allowed?(content_type, byte_size)
        if content_type.in?(Message::VIDEO_TYPES)
          byte_size.between?(1, Message::VIDEO_MAX_BYTES)
        else
          content_type.in?(Checkin::PHOTO_TYPES) && byte_size.between?(1, Checkin::PHOTO_MAX_BYTES)
        end
      end

      def uploads_unavailable
        render json: { error: PhotoStorage.error_message, code: PhotoStorage::ERROR_CODE }, status: :service_unavailable
      end
  end
end
