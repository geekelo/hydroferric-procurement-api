module Api
  module V1
    class FilesController < ApplicationController
      before_action :require_session!

      def create
        upload = params[:file]
        unless upload.respond_to?(:read)
          render json: { error: "Choose a document to upload." }, status: :unprocessable_entity
          return
        end

        filename = upload.original_filename.to_s.strip
        if filename.blank?
          render json: { error: "Choose a document to upload." }, status: :unprocessable_entity
          return
        end

        bytes = upload.read
        if bytes.blank?
          render json: { error: "That file is empty." }, status: :unprocessable_entity
          return
        end
        if bytes.bytesize > StoredFile::MAX_BYTES
          render json: { error: "That file is larger than 15 MB." }, status: :unprocessable_entity
          return
        end

        content_type = StoredFile.content_type_for(filename, upload.content_type)
        unless content_type
          render json: { error: "Use an image, PDF, Word, Excel, PowerPoint, CSV or text file." }, status: :unprocessable_entity
          return
        end

        file = StoredFile.create!(
          id: "file-#{SecureRandom.hex(8)}",
          filename: filename,
          content_type: content_type,
          byte_size: bytes.bytesize,
          data: bytes,
          uploaded_by: current_user_id
        )
        render json: { file: file.as_upload_json }, status: :created
      end

      def show
        send_stored("inline")
      end

      def download
        send_stored("attachment")
      end

      private

      def send_stored(disposition)
        file = StoredFile.find_by(id: params[:id])
        unless file && FileAccess.allowed?(workspace.state, current_user_id, file)
          render json: { error: "File not found." }, status: :not_found
          return
        end

        send_data file.data,
                  filename: file.filename,
                  type: file.content_type,
                  disposition: disposition
      end
    end
  end
end
