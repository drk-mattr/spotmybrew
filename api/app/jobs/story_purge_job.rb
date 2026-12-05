# Borra las stories expiradas (media en R2 y filas). Ver Story.purge_expired!.
class StoryPurgeJob < ApplicationJob
  queue_as :default

  def perform
    Story.purge_expired!
  end
end
