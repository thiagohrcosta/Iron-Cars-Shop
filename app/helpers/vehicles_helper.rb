module VehiclesHelper
  PLACEHOLDERS = {
    "suv" => "home/category-suv.webp",
    "van" => "home/category-suv.webp",
    "wagon" => "home/category-suv.webp",
    "truck" => "home/category-pickup.webp",
    "sedan" => "home/category-sedan.webp",
    "sports" => "home/category-sports.webp",
    "hatchback" => "vehicles/hatchback.webp",
    "electric" => "vehicles/hatchback.webp"
  }.freeze

  def vehicle_cover(vehicle, **options)
    source = vehicle.photos.attached? ? url_for(vehicle.photos.first) : vehicle_placeholder(vehicle)
    image_tag source, alt: vehicle.full_name, **options
  end

  # Stock picture of the same body type, for listings without photos.
  def vehicle_placeholder(vehicle)
    PLACEHOLDERS.fetch(vehicle&.car_model&.body_type, "vehicles/coupe.webp")
  end
end
