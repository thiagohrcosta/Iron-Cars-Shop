module Admin::LeadsHelper
  def lead_negotiation_summary(negotiation)
    if negotiation.accepted? then "Deal closed at #{cents_to_currency(negotiation.price_cents)}"
    elsif negotiation.offer_limit_reached? then "Closed after 3 offers without agreement"
    elsif negotiation.lead_stale_without_offers? then "No offer from the buyer within 72 hours"
    elsif negotiation.seller_replied? then "The seller replied, negotiation is active"
    else "Waiting for the seller to reply"
    end
  end

  # What the board's search looks at: not the buttons, only the lead itself.
  def lead_search_text(lead)
    [ lead.name, lead.email, lead.phone, lead.source.humanize, *lead.interests,
      lead.matched_seller&.full_name, lead.matched_vehicle_listing&.vehicle&.full_name ].compact.join(" ")
  end
end
