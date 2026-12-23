# How far a set of negotiations got. Each stage includes every deal that went
# further, so the funnel only narrows.
class SalesFunnel
  def initialize(negotiations)
    @negotiations = negotiations
  end

  def stages
    messages = NegotiationMessage.where(negotiation: @negotiations)
    paid = Payment.paid.where(negotiation: @negotiations).distinct.pluck(:negotiation_id)
    accepted = paid | @negotiations.accepted.ids
    offered = accepted | messages.offers.distinct.pluck(:negotiation_id)
    talking = offered | messages.from_customers.distinct.pluck(:negotiation_id)

    { "Leads" => @negotiations.count, "In conversation" => talking.size, "Offer made" => offered.size,
      "Accepted" => accepted.size, "Paid" => paid.size }
  end
end
