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

ActiveRecord::Schema[7.0].define(version: 2026_12_01_230000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"
  enable_extension "plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "articles", force: :cascade do |t|
    t.string "article_type"
    t.integer "user_id"
    t.integer "editor_id"
    t.integer "reference_id"
    t.string "featured_image"
    t.string "thumbnail_image"
    t.string "featured_media"
    t.string "introduction"
    t.string "content"
    t.string "title"
    t.datetime "last_updated"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reference_type"
    t.datetime "reference_date_01"
    t.datetime "reference_date_02"
    t.string "location"
    t.index ["title"], name: "index_articles_on_title", unique: true
  end

  create_table "badges", force: :cascade do |t|
    t.string "badge_name"
    t.string "badge_description"
    t.string "badge_image"
    t.string "badge_color"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "badge_type"
  end

  create_table "bots", force: :cascade do |t|
    t.string "channel"
    t.string "bot_name"
    t.boolean "bot_online"
    t.string "disabled_functions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "announcement_interval"
    t.string "announcement"
    t.string "twitch_channel_id"
    t.text "twitch_access_token"
    t.text "twitch_refresh_token"
    t.integer "twitch_expires_in"
    t.datetime "twitch_token_updated_at"
  end

  create_table "categories", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_categories_on_name", unique: true
  end

  create_table "commodities", force: :cascade do |t|
    t.string "symbol"
    t.string "name"
    t.float "sell"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "buy"
    t.integer "refreshPerMinute"
    t.integer "maxInventory"
    t.string "location"
    t.boolean "vice"
    t.boolean "active"
    t.boolean "out_of_date", default: false
    t.integer "inventory", default: 0
    t.boolean "fuel_product", default: false
  end

  create_table "commodity_stubs", force: :cascade do |t|
    t.integer "user_id"
    t.integer "commodity_id"
    t.integer "buy_price"
    t.integer "sell_price"
    t.boolean "flagged"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "control_points", force: :cascade do |t|
    t.string "title"
    t.string "description"
    t.integer "event_id"
    t.integer "location_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "capture_team_id"
  end

  create_table "departments", force: :cascade do |t|
    t.string "title"
    t.string "description"
    t.integer "guildstone_id"
    t.integer "parent_department_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "department_type"
    t.integer "order"
  end

  create_table "discord_users", force: :cascade do |t|
    t.string "username", null: false
    t.string "discord_id"
    t.string "role"
  end

  create_table "donation_audit_events", force: :cascade do |t|
    t.bigint "external_donation_id", null: false
    t.string "event_type", null: false
    t.bigint "actor_user_id"
    t.jsonb "details", default: {}, null: false
    t.string "reason"
    t.datetime "created_at", null: false
    t.index ["external_donation_id"], name: "index_donation_audit_events_on_external_donation_id"
  end

  create_table "donation_sync_runs", force: :cascade do |t|
    t.bigint "extra_life_event_id", null: false
    t.string "campaign_id"
    t.string "kind", null: false
    t.string "status", default: "running", null: false
    t.boolean "complete", default: false, null: false
    t.datetime "fetch_started_at", null: false
    t.datetime "finished_at"
    t.integer "pages", default: 0, null: false
    t.integer "donations_seen", default: 0, null: false
    t.string "error_code"
    t.string "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["extra_life_event_id", "created_at"], name: "index_donation_sync_runs_on_extra_life_event_id_and_created_at"
    t.check_constraint "NOT complete OR status::text = 'succeeded'::text", name: "sync_runs_complete_only_on_success"
    t.check_constraint "status::text = ANY (ARRAY['running'::character varying, 'succeeded'::character varying, 'failed'::character varying]::text[])", name: "sync_runs_status"
  end

  create_table "event_records", force: :cascade do |t|
    t.integer "event_type"
    t.integer "event_id"
    t.datetime "start_time"
    t.datetime "end_time"
    t.integer "duration"
    t.integer "team_id"
    t.integer "control_point_id"
    t.integer "points"
    t.integer "rank_placement"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "action"
  end

  create_table "event_series", force: :cascade do |t|
    t.integer "event_id"
    t.string "title"
    t.boolean "must_join_all"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "event_ship_crews", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "event_ship_id", null: false
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_ship_id"], name: "index_event_ship_crews_on_event_ship_id"
    t.index ["user_id", "event_ship_id"], name: "index_event_ship_crews_on_user_id_and_event_ship_id", unique: true
    t.index ["user_id"], name: "index_event_ship_crews_on_user_id"
  end

  create_table "event_ships", force: :cascade do |t|
    t.integer "usership_id"
    t.integer "event_user_id"
    t.integer "event_id"
    t.string "ship_fid"
    t.string "ship_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "ship"
  end

  create_table "event_teams", force: :cascade do |t|
    t.integer "event_id"
    t.integer "team_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["team_id", "event_id"], name: "one_team_per_event", unique: true
  end

  create_table "event_users", force: :cascade do |t|
    t.integer "user_id"
    t.integer "event_series_id"
    t.integer "event_id"
    t.string "ship_fid"
    t.integer "usership_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "event_id"], name: "index_event_users_on_user_id_and_event_id", unique: true
  end

  create_table "events", force: :cascade do |t|
    t.string "title"
    t.integer "owner_id"
    t.datetime "start_date"
    t.integer "tournament_id"
    t.string "description"
    t.integer "event_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "capture_limit"
    t.string "staff_code"
    t.integer "maximum_attendees"
    t.string "keyword_required"
    t.integer "event_series_id"
    t.boolean "open"
  end

  create_table "external_donations", force: :cascade do |t|
    t.string "provider", default: "tiltify", null: false
    t.string "external_id", null: false
    t.string "campaign_id", null: false
    t.datetime "completed_at"
    t.decimal "amount_value", precision: 12, scale: 2
    t.string "amount_currency"
    t.string "donor_name"
    t.string "provider_status", null: false
    t.string "status_source", default: "provider_list", null: false
    t.bigint "status_confirmed_by_user_id"
    t.datetime "status_confirmed_at"
    t.string "status_note"
    t.datetime "first_seen_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "missing_since"
    t.string "match_outcome", default: "UNPROCESSED", null: false
    t.string "auto_twitch_user_id"
    t.string "manual_twitch_user_id"
    t.string "resolved_twitch_user_id"
    t.bigint "manual_assigned_by_user_id"
    t.datetime "manual_assigned_at"
    t.string "manual_reason"
    t.integer "verification_attempts", default: 0, null: false
    t.datetime "next_verification_at"
    t.string "last_verification_error"
    t.integer "revision", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["campaign_id", "completed_at"], name: "index_external_donations_on_campaign_id_and_completed_at"
    t.index ["match_outcome"], name: "index_external_donations_on_match_outcome"
    t.index ["provider", "external_id"], name: "index_external_donations_on_provider_and_external_id", unique: true
    t.index ["resolved_twitch_user_id"], name: "index_external_donations_on_resolved_twitch_user_id"
    t.check_constraint "NOT resolved_twitch_user_id::text IS DISTINCT FROM COALESCE(manual_twitch_user_id, auto_twitch_user_id)::text", name: "donations_resolved_identity"
    t.check_constraint "manual_twitch_user_id IS NULL OR manual_assigned_by_user_id IS NOT NULL AND manual_assigned_at IS NOT NULL", name: "donations_manual_audited"
    t.check_constraint "provider_status::text = ANY (ARRAY['completed'::character varying, 'pending'::character varying, 'missing'::character varying, 'refunded'::character varying]::text[])", name: "donations_status"
    t.check_constraint "status_source::text = 'provider_list'::text OR status_confirmed_by_user_id IS NOT NULL AND status_confirmed_at IS NOT NULL", name: "donations_status_confirmation_audited"
    t.check_constraint "status_source::text = ANY (ARRAY['provider_list'::character varying, 'operator_confirmed'::character varying]::text[])", name: "donations_status_source"
  end

  create_table "extra_life_event_operators", force: :cascade do |t|
    t.bigint "extra_life_event_id", null: false
    t.bigint "user_id", null: false
    t.bigint "granted_by_user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["extra_life_event_id", "user_id"], name: "index_el_operators_unique", unique: true
  end

  create_table "extra_life_events", force: :cascade do |t|
    t.bigint "bot_id", null: false
    t.string "name", null: false
    t.string "broadcaster_twitch_id", null: false
    t.string "broadcaster_login", null: false
    t.string "tiltify_campaign_url"
    t.string "tiltify_campaign_id"
    t.datetime "stream_start_at", null: false
    t.string "time_zone", default: "America/Vancouver", null: false
    t.boolean "enabled", default: false, null: false
    t.datetime "sync_requested_at"
    t.datetime "last_complete_sync_at"
    t.string "last_sync_status"
    t.string "last_sync_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "donor_tickets_per_dollar"
    t.index ["bot_id"], name: "index_extra_life_events_on_bot_id"
    t.check_constraint "donor_tickets_per_dollar IS NULL OR donor_tickets_per_dollar >= 0 AND donor_tickets_per_dollar <= 1000", name: "extra_life_events_donor_tickets_per_dollar_range"
  end

  create_table "forum_categories", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "forum_comments", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "forum_post_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["forum_post_id"], name: "index_forum_comments_on_forum_post_id"
    t.index ["user_id"], name: "index_forum_comments_on_user_id"
  end

  create_table "forum_posts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "forum_category_id", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["forum_category_id"], name: "index_forum_posts_on_forum_category_id"
    t.index ["user_id"], name: "index_forum_posts_on_user_id"
  end

  create_table "friendships", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "friend_id", null: false
    t.string "status"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "group"
    t.index ["friend_id"], name: "index_friendships_on_friend_id"
    t.index ["user_id", "friend_id"], name: "index_friendships_on_user_id_and_friend_id", unique: true
    t.index ["user_id"], name: "index_friendships_on_user_id"
  end

  create_table "fuelling_accidents", force: :cascade do |t|
    t.bigint "bot_id", null: false
    t.datetime "occurred_at", null: false
    t.date "occurred_on", null: false
    t.string "time_zone", default: "America/Vancouver", null: false
    t.string "source", default: "now", null: false
    t.bigint "recorded_by_id"
    t.datetime "voided_at"
    t.bigint "voided_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bot_id", "occurred_at"], name: "index_fuelling_accidents_on_bot_id_and_occurred_at"
    t.check_constraint "source::text = ANY (ARRAY['now'::character varying, 'historic'::character varying]::text[])", name: "fuelling_accidents_source"
  end

  create_table "giveaway_awards", force: :cascade do |t|
    t.bigint "giveaway_id", null: false
    t.bigint "extra_life_event_id", null: false
    t.string "twitch_user_id", null: false
    t.bigint "draw_attempt_id", null: false
    t.datetime "awarded_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["draw_attempt_id"], name: "index_giveaway_awards_on_draw_attempt_id", unique: true
    t.index ["extra_life_event_id", "twitch_user_id"], name: "index_awards_one_per_account_per_event", unique: true
    t.index ["giveaway_id"], name: "index_giveaway_awards_on_giveaway_id", unique: true
  end

  create_table "giveaway_draw_attempts", force: :cascade do |t|
    t.bigint "giveaway_id", null: false
    t.bigint "extra_life_event_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "cutoff_at", null: false
    t.string "requested_by_twitch_id"
    t.string "blocking_reason"
    t.jsonb "blocking_detail"
    t.bigint "verification_sync_run_id"
    t.jsonb "pool"
    t.jsonb "exclusions"
    t.jsonb "unresolved"
    t.integer "total_weight"
    t.string "result"
    t.string "winner_twitch_user_id"
    t.datetime "finalized_at"
    t.datetime "cancelled_at"
    t.bigint "cancelled_by_user_id"
    t.string "cancel_reason"
    t.string "announcement_state", default: "none", null: false
    t.integer "announcement_attempts", default: 0, null: false
    t.datetime "announced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["giveaway_id"], name: "index_draw_attempts_one_live_per_giveaway", unique: true, where: "((status)::text = ANY ((ARRAY['pending'::character varying, 'finalized'::character varying])::text[]))"
    t.check_constraint "announcement_state::text = ANY (ARRAY['none'::character varying, 'pending'::character varying, 'sent'::character varying]::text[])", name: "draw_attempts_announcement"
    t.check_constraint "status::text <> 'finalized'::text OR finalized_at IS NOT NULL AND pool IS NOT NULL AND (result::text = ANY (ARRAY['winner'::character varying, 'no_eligible_entries'::character varying]::text[])) AND (result::text = 'winner'::text) = (winner_twitch_user_id IS NOT NULL)", name: "draw_attempts_finalized_complete"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'finalized'::character varying, 'cancelled'::character varying]::text[])", name: "draw_attempts_status"
  end

  create_table "giveaway_ticket_sources", force: :cascade do |t|
    t.bigint "giveaway_id", null: false
    t.string "twitch_user_id", null: false
    t.string "source", null: false
    t.boolean "active", default: true, null: false
    t.datetime "granted_at", null: false
    t.datetime "revoked_at"
    t.string "revoke_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["giveaway_id", "twitch_user_id", "source"], name: "index_ticket_sources_unique", unique: true
    t.index ["twitch_user_id"], name: "index_giveaway_ticket_sources_on_twitch_user_id"
    t.check_constraint "active OR revoked_at IS NOT NULL", name: "ticket_sources_revocation"
    t.check_constraint "source::text = ANY (ARRAY['chat'::character varying, 'donor'::character varying]::text[])", name: "ticket_sources_source"
  end

  create_table "giveaway_users", force: :cascade do |t|
    t.integer "user_id"
    t.integer "giveaway_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "tickets", default: 1
    t.index ["user_id", "giveaway_id"], name: "index_giveaway_users_on_user_id_and_giveaway_id", unique: true
  end

  create_table "giveaways", force: :cascade do |t|
    t.integer "bot_id"
    t.string "channel"
    t.string "title"
    t.string "description"
    t.string "winner"
    t.datetime "draw_date"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "mode", default: "single"
    t.integer "cost", default: 0
    t.string "command_name"
    t.bigint "extra_life_event_id"
    t.string "entry_state"
    t.string "winner_twitch_id"
    t.index ["extra_life_event_id"], name: "index_giveaways_on_extra_life_event_id"
    t.index ["id", "extra_life_event_id"], name: "index_giveaways_on_id_and_event", unique: true
    t.check_constraint "extra_life_event_id IS NULL AND entry_state IS NULL OR mode::text = 'extra-life-tiltify'::text AND extra_life_event_id IS NOT NULL AND (entry_state::text = ANY (ARRAY['open'::character varying, 'frozen'::character varying, 'finalized'::character varying]::text[]))", name: "giveaways_event_mode_consistency"
    t.check_constraint "mode::text IS DISTINCT FROM 'extra-life-tiltify'::text OR extra_life_event_id IS NOT NULL", name: "giveaways_event_mode_requires_event"
  end

  create_table "guildstones", force: :cascade do |t|
    t.string "charter"
    t.string "title"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "jwt_denylists", force: :cascade do |t|
    t.string "jti"
    t.datetime "exp"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["jti"], name: "index_jwt_denylists_on_jti"
  end

  create_table "locations", force: :cascade do |t|
    t.string "name"
    t.string "location_type"
    t.string "parent"
    t.boolean "trade_port"
    t.string "image"
    t.string "classification"
    t.string "system"
    t.boolean "habitable"
    t.string "affiliation"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "starfarer_image"
    t.string "ocean_color"
    t.string "surface_color"
    t.string "location_chart"
    t.boolean "ammenities_fuel"
    t.boolean "ammenities_repair"
    t.boolean "ammenities_rearm"
    t.boolean "trade_terminal"
    t.float "mass"
    t.float "periapsis"
    t.float "apoapsis"
    t.integer "slots"
    t.index ["name"], name: "index_locations_on_name", unique: true
  end

  create_table "manufacturers", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.string "origin_location"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "logo"
  end

  create_table "messages", force: :cascade do |t|
    t.integer "user_id"
    t.integer "sender_id"
    t.string "task_id"
    t.text "content"
    t.boolean "read", default: false
    t.string "subject"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "receiver_id"
  end

  create_table "milk_runs", force: :cascade do |t|
    t.integer "user_id"
    t.integer "usership_id"
    t.integer "trade_session_id"
    t.integer "buy_commodity_id"
    t.integer "sell_commodity_id"
    t.integer "sell_commodity_scu"
    t.integer "buy_commodity_scu"
    t.integer "buy_commodity_price"
    t.integer "sell_commodity_price"
    t.integer "max_scu"
    t.integer "used_scu"
    t.integer "profit"
    t.boolean "locked"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "commodity_name"
    t.string "buy_location"
    t.string "sell_location"
  end

  create_table "non_confidences", force: :cascade do |t|
    t.integer "guildstone_id"
    t.integer "user_position_id"
    t.integer "rule_id"
    t.integer "originator_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position_user_id"
    t.integer "position_id"
  end

  create_table "position_nominations", force: :cascade do |t|
    t.integer "position_id"
    t.integer "nominee_id"
    t.string "campaign_description"
    t.text "resume"
    t.integer "nominator_id"
    t.integer "guildstone_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "approved"
    t.index ["nominator_id", "position_id"], name: "index_position_nominations_on_nominator_id_and_position_id", unique: true
  end

  create_table "positions", force: :cascade do |t|
    t.string "title"
    t.string "description"
    t.integer "department_id"
    t.integer "guildstone_id"
    t.integer "term_length_days", default: 185
    t.float "compensation"
    t.integer "parent_position_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "term_start"
  end

  create_table "reviews", force: :cascade do |t|
    t.integer "user_id"
    t.integer "rfa_id"
    t.integer "reviewee_id"
    t.integer "rating"
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "rfa_id"], name: "one_review_per_rfa", unique: true
  end

  create_table "rewards", force: :cascade do |t|
    t.string "title"
    t.float "amount"
  end

  create_table "rfa_products", force: :cascade do |t|
    t.integer "commodity_id"
    t.integer "rfa_id"
    t.float "amount"
    t.float "market_price"
    t.float "selling_price"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rfa_id", "commodity_id"], name: "one_product_per_rfa", unique: true
  end

  create_table "rfas", force: :cascade do |t|
    t.string "title"
    t.string "rsi_username"
    t.string "last_message"
    t.integer "user_id"
    t.integer "status_id"
    t.integer "priority_id"
    t.integer "aec_rewards"
    t.integer "user_assigned_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "usership_id"
    t.float "servicefee", default: 0.0
    t.boolean "users_online"
    t.datetime "accepted_time"
    t.datetime "status_change_time"
    t.datetime "prescheduled_date"
    t.string "rfa_type"
    t.string "location"
    t.string "ship"
  end

  create_table "rsi_users", force: :cascade do |t|
    t.string "username", null: false
    t.string "title"
    t.string "link"
  end

  create_table "rule_proposals", force: :cascade do |t|
    t.string "title"
    t.integer "guildstone_id"
    t.integer "position_id"
    t.integer "proposer_id"
    t.string "description"
    t.integer "term_length_days"
    t.integer "department_id"
    t.boolean "code_enforced"
    t.string "category"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "rules", force: :cascade do |t|
    t.integer "guildstone_id"
    t.integer "position_id"
    t.integer "user_id"
    t.string "description"
    t.integer "term_length_days", default: 185
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title"
    t.integer "department_id"
    t.string "category"
    t.boolean "code_enforced"
  end

  create_table "ship_components", force: :cascade do |t|
    t.string "component_name"
    t.string "component_type"
    t.string "component_manufacturer"
    t.integer "modifier", default: 1
    t.integer "size", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "component_description"
    t.integer "component_price"
    t.string "ship_model"
  end

  create_table "ships", force: :cascade do |t|
    t.string "model"
    t.integer "manufacturer_id"
    t.integer "scu"
    t.integer "crew"
    t.integer "length"
    t.integer "beam"
    t.integer "height"
    t.integer "msrp"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "year_introduced"
    t.string "ship_image_primary"
    t.string "ship_image_secondary"
    t.string "image_topdown"
    t.float "hyd_fuel_capacity"
    t.float "qnt_fuel_capacity"
    t.float "liquid_storage_capacity"
    t.float "mass"
    t.string "vehicle_type"
    t.string "career"
    t.string "role"
    t.integer "size"
    t.integer "hp"
    t.integer "speed"
    t.integer "afterburner_speed"
    t.integer "ifcs_pitch_max"
    t.integer "ifcs_yaw_max"
    t.integer "ifcs_roll_max"
    t.string "shield_face_type"
    t.integer "armor_physical_dmg_reduction"
    t.integer "armor_energy_dmg_reduction"
    t.integer "armor_distortion_dmg_reduction"
    t.integer "armor_em_signal_reduction"
    t.integer "armor_ir_signal_reduction"
    t.integer "armor_cs_signal_reduction"
    t.integer "capacitor_crew_load"
    t.integer "capacitor_crew_regen"
    t.integer "capacitor_turret_load"
    t.integer "capacitor_turret_regen"
    t.string "alt_ship_name"
    t.integer "component_size"
    t.index ["model"], name: "index_ships_on_model", unique: true
  end

  create_table "star_bitizen_race_users", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "star_bitizen_race_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "ship"
    t.integer "win"
    t.float "best_lap"
    t.float "total_time"
    t.integer "usership_id"
    t.string "channel"
    t.index ["star_bitizen_race_id"], name: "index_star_bitizen_race_users_on_star_bitizen_race_id"
    t.index ["user_id", "star_bitizen_race_id"], name: "index_star_bitizen_race_users_on_user_id_and_race_id", unique: true
    t.index ["user_id"], name: "index_star_bitizen_race_users_on_user_id"
  end

  create_table "star_bitizen_races", force: :cascade do |t|
    t.string "race_name"
    t.string "channel_name"
    t.integer "prize_pool", default: 0
    t.integer "laps", default: 1
    t.date "race_date"
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "enabled", default: false
    t.integer "max_laps"
    t.integer "fee"
    t.string "winners"
    t.string "owner_name"
    t.uuid "uuid", default: -> { "gen_random_uuid()" }, null: false
    t.index ["user_id"], name: "index_star_bitizen_races_on_user_id"
    t.index ["uuid"], name: "index_star_bitizen_races_on_uuid", unique: true
  end

  create_table "star_bitizen_runs", force: :cascade do |t|
    t.integer "user_id"
    t.integer "commodity_id"
    t.integer "profit", default: 0
    t.integer "scu", default: 0
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "twitch_channel"
  end

  create_table "stream_overlays", force: :cascade do |t|
    t.bigint "bot_id", null: false
    t.string "token_digest"
    t.datetime "token_rotated_at"
    t.boolean "enabled", default: true, null: false
    t.string "accident_caption", default: "Days since last fuelling accident", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bot_id"], name: "index_stream_overlays_on_bot_id", unique: true
    t.index ["token_digest"], name: "index_stream_overlays_on_token_digest", unique: true
  end

  create_table "stream_wallet_entries", force: :cascade do |t|
    t.bigint "stream_wallet_session_id", null: false
    t.string "kind", null: false
    t.bigint "balance_auec", null: false
    t.bigint "entered_by_id"
    t.string "idempotency_key", null: false
    t.datetime "created_at", null: false
    t.index ["stream_wallet_session_id", "idempotency_key"], name: "index_stream_wallet_entries_idempotency", unique: true
    t.check_constraint "balance_auec >= 0 AND balance_auec <= '999999999999'::bigint", name: "stream_wallet_entries_balance_range"
    t.check_constraint "kind::text = ANY (ARRAY['start'::character varying, 'update'::character varying]::text[])", name: "stream_wallet_entries_kind"
  end

  create_table "stream_wallet_sessions", force: :cascade do |t|
    t.bigint "bot_id", null: false
    t.string "status", default: "active", null: false
    t.bigint "starting_balance_auec", null: false
    t.bigint "current_balance_auec", null: false
    t.datetime "started_at", null: false
    t.datetime "balance_updated_at", null: false
    t.datetime "ended_at"
    t.bigint "started_by_id"
    t.bigint "ended_by_id"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bot_id"], name: "index_stream_wallet_sessions_on_bot_id"
    t.index ["bot_id"], name: "index_stream_wallet_sessions_one_active", unique: true, where: "((status)::text = 'active'::text)"
    t.check_constraint "(status::text = 'ended'::text) = (ended_at IS NOT NULL)", name: "stream_wallet_sessions_ended_at"
    t.check_constraint "starting_balance_auec >= 0 AND starting_balance_auec <= '999999999999'::bigint AND current_balance_auec >= 0 AND current_balance_auec <= '999999999999'::bigint", name: "stream_wallet_sessions_balance_range"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying, 'ended'::character varying]::text[])", name: "stream_wallet_sessions_status"
  end

  create_table "task_managers", force: :cascade do |t|
    t.integer "user_id"
    t.string "task_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "tasks", force: :cascade do |t|
    t.string "name"
    t.string "author"
    t.string "icon"
    t.integer "task_manager_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "state"
    t.string "view"
    t.string "memo_type"
    t.string "memo_text"
  end

  create_table "teams", force: :cascade do |t|
    t.string "team_name"
    t.integer "owner_id"
    t.string "description"
    t.integer "karma"
    t.integer "fame"
    t.string "website"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "team_color"
  end

  create_table "timeline_entries", force: :cascade do |t|
    t.string "title", null: false
    t.string "caption"
    t.integer "year", null: false
    t.integer "month"
    t.integer "day"
    t.bigint "timeline_era_id"
    t.bigint "article_id"
    t.integer "importance", default: 0, null: false
    t.boolean "published", default: true, null: false
    t.string "icon_path"
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id"], name: "index_timeline_entries_on_article_id"
    t.index ["published", "year"], name: "index_timeline_entries_on_published_and_year"
    t.index ["slug"], name: "index_timeline_entries_on_slug", unique: true
    t.index ["timeline_era_id"], name: "index_timeline_entries_on_timeline_era_id"
  end

  create_table "timeline_eras", force: :cascade do |t|
    t.string "name", null: false
    t.string "caption"
    t.integer "start_year", null: false
    t.integer "end_year"
    t.integer "lane", default: 0, null: false
    t.string "color"
    t.integer "position", default: 0, null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "icon_path"
    t.index ["slug"], name: "index_timeline_eras_on_slug", unique: true
    t.index ["start_year"], name: "index_timeline_eras_on_start_year"
  end

  create_table "trade_run_splits", force: :cascade do |t|
    t.integer "traderun_id"
    t.integer "commodity_id"
    t.integer "scu"
    t.float "buy_price"
    t.float "sell_price"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "trade_runs", force: :cascade do |t|
    t.integer "trade_session_id"
    t.string "username"
    t.string "ship"
    t.integer "usership_id"
    t.boolean "split"
    t.integer "commodity_id"
    t.integer "scu"
    t.boolean "locked"
    t.string "buy_location"
    t.string "sell_location"
    t.float "buy_price"
    t.float "sell_price"
    t.boolean "payout_complete"
    t.datetime "last_updated"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "delta"
    t.integer "profit"
    t.string "type"
  end

  create_table "trade_session_users", force: :cascade do |t|
    t.string "username"
    t.string "ships_used"
    t.integer "trade_session_id"
    t.integer "user_id"
    t.integer "pay_amount"
    t.integer "transaction_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "trade_sessions", force: :cascade do |t|
    t.boolean "locked"
    t.integer "profit_vector_pilots"
    t.integer "profit_vector_security"
    t.integer "profit_vector_corporation"
    t.boolean "payout_complete"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "session_date"
    t.integer "owner_id"
    t.string "session_users"
  end

  create_table "transactions", force: :cascade do |t|
    t.integer "amount"
    t.bigint "sender_id"
    t.bigint "receiver_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["receiver_id"], name: "index_transactions_on_receiver_id"
    t.index ["sender_id"], name: "index_transactions_on_sender_id"
  end

  create_table "twitch_accounts", force: :cascade do |t|
    t.string "twitch_user_id", null: false
    t.string "login", null: false
    t.string "display_name"
    t.bigint "user_id"
    t.string "link_conflict"
    t.datetime "last_resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((login)::text)", name: "index_twitch_accounts_on_lower_login"
    t.index ["twitch_user_id"], name: "index_twitch_accounts_on_twitch_user_id", unique: true
  end

  create_table "user_badges", force: :cascade do |t|
    t.integer "user_id"
    t.integer "badge_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "badge_id"], name: "one_badge_per_user", unique: true
  end

  create_table "user_position_histories", force: :cascade do |t|
    t.integer "user_id"
    t.string "title"
    t.string "description"
    t.integer "department_id"
    t.date "term_end"
    t.float "compensation"
    t.integer "guildstone_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "nomination_id"
    t.boolean "active"
    t.integer "position_id"
    t.integer "term_length_days"
  end

  create_table "user_positions", force: :cascade do |t|
    t.integer "user_id"
    t.string "title"
    t.string "description"
    t.integer "department_id"
    t.float "compensation"
    t.integer "position_id"
    t.integer "guildstone_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "nomination_id"
    t.integer "term_length_days"
  end

  create_table "user_skills", force: :cascade do |t|
    t.string "skill_name"
    t.integer "value", default: 0
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "specialty", default: "none"
    t.index ["user_id"], name: "index_user_skills_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "username", null: false
    t.integer "user_type", default: 100
    t.string "profile_image"
    t.string "provider"
    t.string "uid"
    t.string "rsi_username"
    t.boolean "rsi_verify"
    t.integer "aec", default: 0, null: false
    t.integer "fame", default: 0, null: false
    t.integer "karma", default: 0, null: false
    t.datetime "last_login"
    t.string "desktop_background"
    t.string "org_title"
    t.string "crew_title"
    t.string "error"
    t.integer "background_style"
    t.string "online_status"
    t.string "twitch_username"
    t.integer "twitch_id"
    t.integer "asl_number"
    t.string "font_name", default: "Arial"
    t.string "font_color", default: "#000000"
    t.string "accent_color", default: "#000000"
    t.string "background_color", default: "#FFFFFF"
    t.integer "font_size", default: 14
    t.index ["asl_number"], name: "index_users_on_asl_number", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["rsi_username"], name: "index_users_on_rsi_username", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  create_table "usership_components", force: :cascade do |t|
    t.integer "powered", default: 1
    t.bigint "usership_id", null: false
    t.bigint "ship_components_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "health", default: 100
    t.index ["ship_components_id"], name: "index_usership_components_on_ship_components_id"
    t.index ["usership_id"], name: "index_usership_components_on_usership_id"
  end

  create_table "userships", force: :cascade do |t|
    t.string "ship_name"
    t.string "ship_image"
    t.integer "year_purchased"
    t.string "description"
    t.integer "user_id"
    t.boolean "show_information"
    t.boolean "primary"
    t.boolean "fleetship"
    t.string "paint"
    t.datetime "created_at", default: -> { "now()" }, null: false
    t.datetime "updated_at", default: -> { "now()" }, null: false
    t.string "ship_serial"
    t.integer "pledge_id"
    t.string "pledge_name"
    t.date "pledge_date"
    t.string "pledge_cost"
    t.boolean "lti"
    t.boolean "warbond"
    t.string "source", default: "manual"
    t.string "fid"
    t.string "model"
    t.integer "boost"
    t.integer "health", default: 100
    t.integer "topspeed"
    t.integer "dexterity"
    t.bigint "ship_id"
    t.index ["ship_id"], name: "index_userships_on_ship_id"
  end

  create_table "votes", force: :cascade do |t|
    t.boolean "vote"
    t.integer "user_id"
    t.integer "position_id"
    t.integer "rule_proposal_id"
    t.integer "position_nomination_id"
    t.string "feedback"
    t.integer "guildstone_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "non_confidence_id"
    t.integer "user_position_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "donation_audit_events", "external_donations"
  add_foreign_key "donation_audit_events", "users", column: "actor_user_id"
  add_foreign_key "donation_sync_runs", "extra_life_events"
  add_foreign_key "event_ship_crews", "event_ships"
  add_foreign_key "event_ship_crews", "users"
  add_foreign_key "external_donations", "twitch_accounts", column: "auto_twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "external_donations", "twitch_accounts", column: "manual_twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "external_donations", "twitch_accounts", column: "resolved_twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "external_donations", "users", column: "manual_assigned_by_user_id"
  add_foreign_key "external_donations", "users", column: "status_confirmed_by_user_id"
  add_foreign_key "extra_life_event_operators", "extra_life_events"
  add_foreign_key "extra_life_event_operators", "users"
  add_foreign_key "extra_life_events", "bots"
  add_foreign_key "forum_comments", "forum_posts"
  add_foreign_key "forum_comments", "users"
  add_foreign_key "forum_posts", "forum_categories"
  add_foreign_key "forum_posts", "users"
  add_foreign_key "friendships", "users"
  add_foreign_key "friendships", "users", column: "friend_id"
  add_foreign_key "fuelling_accidents", "bots"
  add_foreign_key "fuelling_accidents", "users", column: "recorded_by_id"
  add_foreign_key "fuelling_accidents", "users", column: "voided_by_id"
  add_foreign_key "giveaway_awards", "extra_life_events"
  add_foreign_key "giveaway_awards", "giveaway_draw_attempts", column: "draw_attempt_id"
  add_foreign_key "giveaway_awards", "giveaways", name: "fk_giveaway_awards_giveaway_event"
  add_foreign_key "giveaway_awards", "twitch_accounts", column: "twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "giveaway_draw_attempts", "donation_sync_runs", column: "verification_sync_run_id"
  add_foreign_key "giveaway_draw_attempts", "extra_life_events"
  add_foreign_key "giveaway_draw_attempts", "giveaways"
  add_foreign_key "giveaway_draw_attempts", "twitch_accounts", column: "winner_twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "giveaway_draw_attempts", "users", column: "cancelled_by_user_id"
  add_foreign_key "giveaway_ticket_sources", "giveaways"
  add_foreign_key "giveaway_ticket_sources", "twitch_accounts", column: "twitch_user_id", primary_key: "twitch_user_id"
  add_foreign_key "giveaways", "extra_life_events"
  add_foreign_key "star_bitizen_race_users", "star_bitizen_races"
  add_foreign_key "star_bitizen_race_users", "users"
  add_foreign_key "star_bitizen_races", "users"
  add_foreign_key "stream_overlays", "bots"
  add_foreign_key "stream_wallet_entries", "stream_wallet_sessions"
  add_foreign_key "stream_wallet_entries", "users", column: "entered_by_id"
  add_foreign_key "stream_wallet_sessions", "bots"
  add_foreign_key "stream_wallet_sessions", "users", column: "ended_by_id"
  add_foreign_key "stream_wallet_sessions", "users", column: "started_by_id"
  add_foreign_key "timeline_entries", "articles", on_delete: :nullify
  add_foreign_key "timeline_entries", "timeline_eras", on_delete: :nullify
  add_foreign_key "transactions", "users", column: "receiver_id"
  add_foreign_key "transactions", "users", column: "sender_id"
  add_foreign_key "twitch_accounts", "users"
  add_foreign_key "user_skills", "users"
  add_foreign_key "usership_components", "ship_components", column: "ship_components_id"
  add_foreign_key "usership_components", "userships"
  add_foreign_key "userships", "ships"
end
