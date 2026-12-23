# What the admin follows about the marketplace's sales: the money buyers paid
# through Kinko, the shop's commission and what each seller received.
class SalesReport
  TOP_SELLERS = 10

  SellerTotal = Data.define(:seller, :sales, :sold_cents, :commission_cents, :received_cents)

  def sales
    Payment.sales
  end

  def latest
    sales.order(paid_at: :desc, id: :desc).includes(:payout, negotiation: [ :seller, :buyer, { vehicle: { car_model: :brand } } ])
  end

  def count
    @count ||= sales.count
  end

  def sold_cents
    @sold_cents ||= sales.sum(:amount_cents)
  end

  def commission_cents
    @commission_cents ||= sales.sum(:platform_fee_cents)
  end

  def refunded_cents
    @refunded_cents ||= sales.sum(:amount_refunded_cents)
  end

  def received_cents
    @received_cents ||= payouts.paid.sum(:amount_cents)
  end

  # Still on the way to a seller, or refused by Kinko and waiting for an admin.
  def owed_cents
    @owed_cents ||= payouts.where(status: %w[pending failed]).sum(:amount_cents)
  end

  def top_sellers
    @top_sellers ||= begin
      totals = totals_by_seller
      sellers = User.where(id: totals.map(&:first)).index_by(&:id)
      totals.map { |seller_id, *amounts| SellerTotal.new(sellers.fetch(seller_id), *amounts.map(&:to_i)) }
    end
  end

  private

  def payouts
    Payout.where(payment: sales)
  end

  # A payment has at most one payout, so the join never counts a sale twice.
  def totals_by_seller
    sales.joins(:negotiation).left_joins(:payout)
      .group("negotiations.seller_id").order(Arel.sql("SUM(payments.amount_cents) DESC")).limit(TOP_SELLERS)
      .pluck(Arel.sql("negotiations.seller_id"), Arel.sql("COUNT(*)"), Arel.sql("SUM(payments.amount_cents)"),
             Arel.sql("SUM(payments.platform_fee_cents)"),
             Arel.sql("COALESCE(SUM(payouts.amount_cents) FILTER (WHERE payouts.status = 'paid'), 0)"))
  end
end
