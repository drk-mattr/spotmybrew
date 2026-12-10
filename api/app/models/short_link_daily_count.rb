class ShortLinkDailyCount < ApplicationRecord
  DIMENSIONS = %w[via platform country referrer].freeze
  belongs_to :short_link
end
