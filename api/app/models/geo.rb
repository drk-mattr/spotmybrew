module Geo
  EARTH_RADIUS_M = 6_371_000

  # Distancia en metros entre dos coordenadas (haversine).
  def self.distance_m(lat1, lng1, lat2, lng2)
    rad = Math::PI / 180
    dlat = (lat2.to_f - lat1.to_f) * rad
    dlng = (lng2.to_f - lng1.to_f) * rad
    a = Math.sin(dlat / 2)**2 + Math.cos(lat1.to_f * rad) * Math.cos(lat2.to_f * rad) * Math.sin(dlng / 2)**2
    (2 * EARTH_RADIUS_M * Math.asin(Math.sqrt(a))).round
  end
end
