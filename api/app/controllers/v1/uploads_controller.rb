module V1
  # Prepara una subida directa a R2. El cliente hace PUT del archivo a `direct_upload.url`
  # con `direct_upload.headers`, y después manda `signed_id` en el check-in o en el avatar.
  class UploadsController < ApplicationController
    # POST /v1/uploads { filename, byte_size, checksum (MD5 base64), content_type }
    def create
      attrs = params.require(:blob).permit(:filename, :byte_size, :checksum, :content_type)

      unless attrs[:content_type].in?(Checkin::PHOTO_TYPES) && attrs[:byte_size].to_i.between?(1, Checkin::PHOTO_MAX_BYTES)
        return render json: { error: "Solo fotos JPG, PNG, WEBP o HEIC de hasta 10 MB" }, status: :unprocessable_entity
      end

      blob = ActiveStorage::Blob.create_before_direct_upload!(
        filename: attrs[:filename], byte_size: attrs[:byte_size].to_i,
        checksum: attrs[:checksum], content_type: attrs[:content_type]
      )

      render json: {
        signed_id: blob.signed_id,
        direct_upload: { url: blob.service_url_for_direct_upload, headers: blob.service_headers_for_direct_upload }
      }, status: :created
    end
  end
end
