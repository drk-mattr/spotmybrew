# Quién vio una story y cuándo (la primera vez). El autor no cuenta. Se borran con la story.
class StoryView < ApplicationRecord
  belongs_to :story
  belongs_to :user

  validates :story_id, uniqueness: { scope: :user_id }

  after_create :refresh_count
  after_create -> { StoryDailyStat.bump!(:views) }
  after_destroy :refresh_count

  private
    def refresh_count
      story.update_columns(views_count: story.views.count) unless story.destroyed?
    end
end
