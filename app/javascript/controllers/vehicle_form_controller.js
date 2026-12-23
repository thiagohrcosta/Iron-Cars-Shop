import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "vin",
    "vinStatus",
    "brand",
    "model",
    "year",
    "mileage",
    "transmission",
    "fuelType",
    "drivetrain",
    "doors",
    "seats",
    "titleStatus",
    "price",
    "currency",
    "photos",
    "photoCount",
    "photoGallery",
    "previewImage",
    "previewPrice",
    "previewName",
    "previewMileage",
    "previewSpecs",
    "previewTitle"
  ]

  static values = { modelsByBrand: Object }

  connect() {
    this.populateModels()
    this.checkVin()
    this.updatePreview()
  }

  brandChanged() {
    this.populateModels()
    this.updatePreview()
  }

  checkVin() {
    const { value } = this.vinTarget
    const valid = /^\d{17}$/.test(value)

    this.vinStatusTarget.dataset.state = value === "" ? "" : valid ? "valid" : "invalid"
    this.vinStatusTarget.textContent = valid ? "Looks good: 17 digits." : `Exactly 17 digits${value ? ` (${value.length} so far)` : ""}.`
  }

  photosChanged() {
    const photos = [ ...this.photosTarget.files ].filter((file) => file.type.startsWith("image/"))

    this.photoCountTarget.textContent = photos.length
      ? `${photos.length} ${photos.length === 1 ? "photo" : "photos"} selected. The first one is the cover.`
      : "The first photo is the cover."
    this.photoUrls?.forEach((url) => URL.revokeObjectURL(url))
    this.photoUrls = photos.map((photo) => URL.createObjectURL(photo))
    this.photoGalleryTarget.replaceChildren(...this.photoUrls.map((url) => Object.assign(new Image(), { src: url, alt: "" })))

    this.placeholder ??= this.previewImageTarget.src
    this.previewImageTarget.src = this.photoUrls[0] ?? this.placeholder
  }

  updatePreview() {
    this.previewNameTarget.textContent = [ this.chosen(this.yearTarget), this.chosen(this.brandTarget) || "Brand", this.chosen(this.modelTarget) || "Model" ].join(" ")
    this.previewMileageTarget.textContent = `${Number(this.mileageTarget.value).toLocaleString("en-US")} miles`
    this.previewTitleTarget.textContent = `${this.chosen(this.titleStatusTarget)} title`

    const doors = this.chosen(this.doorsTarget)
    const seats = this.chosen(this.seatsTarget)
    this.previewSpecsTarget.textContent = [
      this.chosen(this.transmissionTarget), this.chosen(this.fuelTypeTarget), this.chosen(this.drivetrainTarget),
      doors && `${doors} doors`, seats && `${seats} seats`
    ].filter(Boolean).join(" · ")

    this.previewPriceTarget.textContent = new Intl.NumberFormat("en-US", {
      style: "currency", currency: this.chosen(this.currencyTarget), maximumFractionDigits: 0
    }).format(Number(this.priceTarget.value))
  }

  populateModels() {
    const brandId = this.brandTarget.value
    const currentModel = this.modelTarget.value
    const models = this.modelsByBrandValue[brandId] || []

    this.modelTarget.innerHTML = ""
    this.modelTarget.add(new Option("Select model", ""))

    models.forEach(([name, id]) => {
      this.modelTarget.add(new Option(name, id))
    })

    this.modelTarget.disabled = models.length === 0

    const hasCurrent = models.some(([, id]) => String(id) === String(currentModel))
    if (hasCurrent) this.modelTarget.value = currentModel
  }

  // The label of the chosen option, or "" while the select is on its blank prompt.
  chosen(select) {
    return select.value ? select.selectedOptions[0].textContent.trim() : ""
  }
}
