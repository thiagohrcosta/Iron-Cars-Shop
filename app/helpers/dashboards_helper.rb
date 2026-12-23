module DashboardsHelper
  STAGES = {
    paid: "Paid",
    accepted: "Accepted",
    rejected: "Declined",
    offer: "Offer to review",
    talking: "In conversation",
    lead: "New lead"
  }.freeze

  def app_nav_link(label, path, icon:, badge: nil, active: current_page?(path) && !path.include?("#"))
    link_to path, class: "app-nav__link", "aria-current": ("page" if active) do
      safe_join([ icon(icon), tag.span(label), (tag.b(number_with_delimiter(badge)) if badge.to_i.positive?) ].compact, " ")
    end
  end

  def stage_badge(negotiation)
    stage = if negotiation.payments.any?(&:paid?) then :paid
    elsif !negotiation.pending? then negotiation.status.to_sym
    elsif negotiation.offer_active? then :offer
    elsif negotiation.negotiation_messages.any? { |message| message.user_id != negotiation.seller_id } then :talking
    else :lead
    end
    tag.span STAGES[stage], class: "stage stage--#{stage}"
  end

  def change_tag(change, suffix: "%", note: nil)
    return tag.small("No data last month", class: "change") if change.nil?

    direction = change.negative? ? "down" : "up"
    tag.small class: "change change--#{direction}" do
      safe_join([ icon("trend"), "#{"+" unless change.negative?}#{change}#{suffix}", (tag.span(note) if note) ].compact, " ")
    end
  end

  # Sums a daily series into at most 31 points, and labels about six of them.
  def chart_buckets(series)
    buckets = series.each_slice((series.size / 31.0).ceil).to_a
    label_every = (buckets.size / 6.0).ceil

    buckets.each_with_index.map do |days, index|
      first, last = days.values_at(0, -1).map { |day| Date.parse(day[:date]).strftime("%b %-d") }
      { label: (first if (index % label_every).zero?), title: [ first, last ].uniq.join(" – "), value: days.sum { |day| day[:value] } }
    end
  end

  # Turns values into "x,y" points for an SVG viewBox, leaving room for the stroke.
  def chart_points(values, width:, height:, ceiling: values.max)
    step = width / [ values.size - 1, 1 ].max.to_f
    values.each_with_index.map do |value, index|
      ratio = ceiling.to_f.positive? ? value / ceiling.to_f : 0
      [ (index * step).round(1), (height - ratio * height).round(1) ]
    end
  end

  # The next 1, 2 or 5 times a power of ten above the highest value.
  def chart_ceiling(values)
    highest = values.max.to_f
    return 1_000 unless highest.positive?

    magnitude = 10**Math.log10(highest).floor
    [ 1, 2, 5, 10 ].map { |step| step * magnitude }.find { |limit| limit >= highest }
  end
end
