module V1
  class FeedController < ApplicationController
    # scope=city es público (la portada lo muestra); scope=friends necesita sesión y solo trae
    # amigos (follow mutuo: yo los sigo y ellos me siguen) más mis propios check-ins.
    allow_public_access only: :index
    public_rate_limit to: 300, only: :index

    # Feed "Cerca": kilómetros (default 50; se ajusta a 1..200).
    NEARBY_RADIUS_KM = 1..200
    NEARBY_DEFAULT_KM = 50

    # GET /v1/feed?scope=friends|nearby|city&lat=&lng=&radius_km=50&city=tijuana&before=<id>
    # nearby con lat/lng: check-ins de lugares a menos de radius_km, de cualquier ciudad. nearby sin lat/lng
    # y city: los de la ciudad (default Tijuana). Fuera de friends la respuesta trae `area_name`.
    def index
      return for_you if params[:scope] == "for_you"
      return require_authentication if params[:scope] == "friends" && current_user.nil?

      scope = Checkin.visible_to(current_user).with_includes
      if params[:scope] == "friends"
        friends = scope.where(user_id: User.friends_of(current_user).select(:id))
        return render_checkins_page(friends.or(scope.where(user_id: current_user.id)))
      end

      lat, lng = coords
      if params[:scope] == "nearby" && lat
        radius = radius_km_param(NEARBY_DEFAULT_KM, NEARBY_RADIUS_KM) * 1000
        cafes = Cafe.where(checkins_count: 1..).select(:id, :lat, :lng, :city_name).within(lat, lng, radius).map(&:first)
        area = Cafe.area_name(cafes, lat: lat, lng: lng)
        scope = scope.where(cafe_id: cafes.map(&:id))
      else
        city = params.fetch(:city, Rails.configuration.x.default_city)
        area = Cafe.in_city(city).where.not(city_name: nil).pick(:city_name)
        scope = scope.joins(:cafe).merge(Cafe.in_city(city))
      end

      render_checkins_page(scope, area_name: area)
    end

    private
      # GET /v1/feed?scope=for_you&lat=&lng=&cursor= — "Para ti": lo mío + gente que sigo + reposts de gente
      # que sigo + todo lo de lugares a ≤ 50 km (sin lat/lng: la ciudad por defecto). Cada check-in sale una vez
      # con la razón más fuerte (own > friend > following > repost > nearby), ordenado por fecha del evento.
      # Sin sesión es solo "nearby" (con la misma forma de respuesta).
      def for_you
        cafes, area = nearby_cafes
        feed = EventFeed.new(for_you_branches(cafes), cursor: params[:cursor], viewer: current_user)
        render json: { items: feed.as_json_items, next_cursor: feed.next_cursor, area_name: area }
      end

      # [ids o subconsulta de lugares cercanos, area_name]
      def nearby_cafes
        lat, lng = coords
        if lat
          radius = radius_km_param(NEARBY_DEFAULT_KM, NEARBY_RADIUS_KM) * 1000
          cafes = Cafe.where(checkins_count: 1..).select(:id, :lat, :lng, :city_name).within(lat, lng, radius).map(&:first)
          [ cafes.map(&:id), Cafe.area_name(cafes, lat: lat, lng: lng) ]
        else
          city = params.fetch(:city, Rails.configuration.x.default_city)
          [ Cafe.in_city(city).select(:id), Cafe.in_city(city).where.not(city_name: nil).pick(:city_name) ]
        end
      end

      # Ramas exclusivas entre sí (ver EventFeed): un check-in solo puede salir por una.
      def for_you_branches(cafe_ids)
        visible = User.without_blocks_with(current_user).select(:id)
        nearby = Checkin.where(cafe_id: cafe_ids, user_id: visible)
          .select(EventFeed.select_sql(checkin_id: "checkins.id", event_at: "checkins.created_at", reason: "nearby"))
        return [ nearby ] unless current_user

        me = current_user.id
        followed = Follow.where(follower_id: me).select(:followed_id)
        follows_me = Follow.where(followed_id: me).select(:follower_id)
        friend_or_following = "CASE WHEN checkins.user_id IN (#{follows_me.to_sql}) THEN #{EventFeed::REASONS.index('friend')} " \
          "ELSE #{EventFeed::REASONS.index('following')} END"
        # Reposts de gente que sigo de check-ins que no son míos ni de gente que sigo; el más reciente por check-in.
        reposts = Repost.joins(:checkin).where(user_id: followed).where(user_id: visible)
          .where(checkins: { user_id: visible }).where.not(checkins: { user_id: me }).where.not(checkins: { user_id: followed })
        [
          Checkin.where(user_id: me)
            .select(EventFeed.select_sql(checkin_id: "checkins.id", event_at: "checkins.created_at", reason: "own")),
          Checkin.where(user_id: followed).where(user_id: visible)
            .select(EventFeed.select_sql(checkin_id: "checkins.id", event_at: "checkins.created_at", reason: friend_or_following)),
          reposts.select("DISTINCT ON (reposts.checkin_id) " + EventFeed.select_sql(checkin_id: "reposts.checkin_id",
            event_at: "reposts.created_at", reason: "repost", reposter_id: "reposts.user_id", repost_id: "reposts.id"))
            .order("reposts.checkin_id", "reposts.created_at DESC", "reposts.id DESC"),
          nearby.where.not(user_id: me).where.not(user_id: followed)
            .where.not(id: Repost.where(user_id: followed).where(user_id: visible).select(:checkin_id))
        ]
      end
  end
end
