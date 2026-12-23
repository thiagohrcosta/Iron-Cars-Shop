# The admin's lead pipeline: every lead in its stage, and the numbers above the board.
class LeadBoard
  def leads
    @leads ||= Lead.includes(:matched_seller, matched_vehicle_listing: { vehicle: { car_model: :brand } }, negotiations: :negotiation_messages)
      .order(updated_at: :desc, created_at: :desc).to_a
  end

  def stages
    @stages ||= Lead::PIPELINE_STAGES.index_with { |stage| by_stage.fetch(stage, []) }
  end

  def added_today
    leads.count { |lead| lead.created_at.today? }
  end

  # Open leads nobody was assigned to yet.
  def unassigned
    leads.count { |lead| !lead.distributed? && !lead.pipeline_lost? && !lead.won? }
  end

  def win_rate
    leads.empty? ? 0 : (stages["won"].size * 100.0 / leads.size).round
  end

  private

  def by_stage
    @by_stage ||= leads.group_by(&:pipeline_stage)
  end
end
