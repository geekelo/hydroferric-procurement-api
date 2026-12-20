# A signed-in officer can open a stored file when they uploaded it
# or when the file is attached to a record they are allowed to see.
class FileAccess
  def self.allowed?(state, user_id, file)
    new(state, user_id, file).allowed?
  end

  def initialize(state, user_id, file)
    @state = state || {}
    @user_id = user_id
    @file = file
  end

  def allowed?
    return false if @user_id.blank? || @file.blank?
    return true if @file.uploaded_by == @user_id

    referenced?(WorkspaceScope.for_user(@state, @user_id), @file.id)
  end

  private

  def referenced?(state, file_id)
    file_ids(state).include?(file_id)
  end

  def file_ids(state)
    ids = []
    Array(state["requests"]).each do |request|
      Array(request["attachments"]).each { |item| ids << item["fileId"] }
    end
    Array(state["projects"]).each do |project|
      Array(project["documents"]).each do |document|
        ids << document["fileId"]
        ids << document["receiptFileId"]
      end
    end
    Array(state["quotations"]).each { |item| ids << item["fileId"] }
    Array(state["invoices"]).each { |item| ids << item["fileId"] }
    Array(state["payments"]).each do |payment|
      Array(payment["disbursements"]).each { |item| ids << item["fileId"] }
    end
    ids.compact_blank.to_set
  end
end
