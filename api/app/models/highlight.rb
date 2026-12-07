# Destacada (v8): colección con nombre de stories del autor (vivas o archivadas), fija en su perfil. Solo la ven
# usuarios con sesión, sin bloqueos de por medio y si el autor no está suspendido. Verla no cuenta como vista.
class Highlight < ApplicationRecord
  MAX_PER_USER = 50
  MAX_STORIES = 100
  TITLE_MAX = 30

  # Algo que no se puede hacer con la destacada (stories ajenas, límites…) → 422.
  class Invalid < StandardError; end

  belongs_to :user
  belongs_to :cover_story, class_name: "Story", optional: true
  has_many :items, -> { order(:position, :id) }, class_name: "HighlightItem", dependent: :delete_all, inverse_of: :highlight
  has_many :stories, through: :items

  normalizes :title, with: ->(text) { text.to_s.squish }

  validates :title, presence: true, length: { maximum: TITLE_MAX }

  scope :ordered, -> { order(:position, id: :desc) }
  # De autores no suspendidos, sin bloqueo en ninguna dirección con `viewer` y visibles por privacidad (v10).
  scope :visible_to, ->(viewer) { where(user_id: User.content_visible_to(viewer).select(:id)) }

  # Crea la destacada de `user` con sus stories (en ese orden) y la pone primero en su perfil.
  def self.create_for!(user, title:, story_ids:, cover_story_id: nil)
    ids = clean_ids(story_ids)
    raise Invalid, I18n.t("api.highlight_stories_required") if ids.empty?

    transaction do
      user.lock!
      raise Invalid, I18n.t("api.too_many_highlights", count: MAX_PER_USER) if user.highlights.count >= MAX_PER_USER

      highlight = user.highlights.create!(title: title, position: (user.highlights.minimum(:position) || 1) - 1)
      highlight.replace_stories!(ids)
      highlight.set_cover!(cover_story_id.presence)
      highlight
    end
  end

  # Cambios parciales: título, portada, agregar/quitar stories o el orden completo (`story_ids`).
  def apply!(attrs)
    transaction do
      self.title = attrs[:title] if attrs.key?(:title)
      save! if changed?
      if attrs.key?(:story_ids)
        replace_stories!(self.class.clean_ids(attrs[:story_ids]))
      else
        remove_stories!(self.class.clean_ids(attrs[:remove_story_ids])) if attrs.key?(:remove_story_ids)
        add_stories!(self.class.clean_ids(attrs[:add_story_ids])) if attrs.key?(:add_story_ids)
      end
      attrs.key?(:cover_story_id) ? set_cover!(attrs[:cover_story_id].presence) : ensure_cover!
      touch
    end
    self
  end

  def replace_stories!(ids)
    check_stories!(ids)
    items.delete_all
    insert_items(ids, 0)
    items.reset
  end

  def add_stories!(ids)
    ids -= items.pluck(:story_id)
    return if ids.empty?

    check_stories!(ids)
    raise Invalid, I18n.t("api.too_many_highlight_stories", count: MAX_STORIES) if items.count + ids.size > MAX_STORIES

    insert_items(ids, (items.maximum(:position) || -1) + 1)
    items.reset
  end

  def remove_stories!(ids)
    items.where(story_id: ids).delete_all
    items.reset
  end

  # La portada tiene que ser una de sus stories; sin portada (o nil) queda la primera.
  def set_cover!(story_id)
    if story_id && !items.exists?(story_id: story_id.to_i)
      raise Invalid, I18n.t("api.highlight_cover_invalid")
    end

    update_columns(cover_story_id: story_id&.to_i)
    ensure_cover!
  end

  # Si la portada ya no está en la destacada, pasa a la primera que quede (o null).
  def ensure_cover!
    return if cover_story_id && items.exists?(story_id: cover_story_id)

    update_columns(cover_story_id: items.first&.story_id)
  end

  def deletable_by?(viewer)
    viewer && (viewer.id == user_id || viewer.admin?)
  end

  def self.clean_ids(ids)
    Array(ids).map { Integer(_1.to_s, exception: false) }.compact.uniq
  end

  # Ordena las destacadas de `user`: `ids` primero (en ese orden), las demás después como estaban.
  def self.reorder_for!(user, ids)
    ids = clean_ids(ids)
    own = user.highlights.ordered.pluck(:id)
    raise Invalid, I18n.t("api.highlight_not_yours") unless (ids - own).empty?

    transaction do
      (ids + (own - ids)).each_with_index { |id, index| where(id: id).update_all(position: index) }
    end
  end

  private
    def check_stories!(ids)
      raise Invalid, I18n.t("api.too_many_highlight_stories", count: MAX_STORIES) if ids.size > MAX_STORIES
      raise Invalid, I18n.t("api.highlight_story_not_yours") if user.stories.where(id: ids).count != ids.size
    end

    def insert_items(ids, start)
      return if ids.empty?

      now = Time.current
      HighlightItem.insert_all!(ids.each_with_index.map { |story_id, i| { highlight_id: id, story_id: story_id, position: start + i, created_at: now } })
    end
end
