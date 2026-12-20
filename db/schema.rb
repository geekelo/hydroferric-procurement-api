# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_20_072000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "api_sessions", force: :cascade do |t|
    t.string "token"
    t.string "user_external_id"
    t.datetime "last_seen_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_api_sessions_on_token", unique: true
  end

  create_table "stored_files", id: :string, force: :cascade do |t|
    t.string "filename", null: false
    t.string "content_type", null: false
    t.integer "byte_size", null: false
    t.binary "data", null: false
    t.string "uploaded_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["uploaded_by"], name: "index_stored_files_on_uploaded_by"
  end

  create_table "workspaces", force: :cascade do |t|
    t.json "payload"
    t.integer "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end
end
