# /verify_rsi: a page anyone can be sent to, to prove which RSI handle is theirs on their Citadel
# account. They paste a code into their RSI dossier bio and we read it back with RsiUser.bio_proof,
# the same check the desktop RSI Activate app uses. Only the account's RSI handle and RSI-verified
# flag change here; the org title and user type sync stays with the desktop app.
class RsiVerificationsController < ApplicationController
  def show
    unless user_signed_in?
      # Discord sign-in brings them back here (Users::OmniauthCallbacksController#discord).
      session[:return_to_rsi_verify] = true
      @rsi_verify_share = true # link unfurlers are never signed in: give them the share tags
      render "codex/auto_redirect_to_discord" and return
    end

    session.delete(:return_to_rsi_verify)
    @code = verification_code
    @handle = params[:handle].presence || current_user.rsi_username
  end

  def create
    return redirect_to(verify_rsi_path) unless user_signed_in?

    handle = params[:rsi_username].to_s.strip
    if handle.blank?
      return redirect_to(verify_rsi_path, alert: "Type your RSI handle first.")
    end

    holder = User.where("lower(rsi_username) = ?", handle.downcase).where.not(id: current_user.id).first
    if holder
      return redirect_to(verify_rsi_path(handle: handle),
                         alert: "The handle \"#{handle}\" is already linked to another Citadel account. Ask a Citadel admin to move it to this one.")
    end

    proof = RsiUser.bio_proof(handle, verification_code)
    unless proof[:verified]
      return redirect_to(verify_rsi_path(handle: handle), alert: failure_message(proof[:reason], handle))
    end

    if current_user.update(rsi_username: proof[:handle], rsi_verify: true)
      session.delete(:rsi_verify_code)
      redirect_to verify_rsi_path, notice: "Verified! #{proof[:handle]} is now the RSI handle on your Citadel account. You can take the code out of your RSI bio."
    else
      redirect_to verify_rsi_path(handle: handle), alert: "We checked your bio but couldn't save the handle: #{current_user.errors.full_messages.to_sentence}"
    end
  end

  private

  # One code per browser session, so it survives a trip to the RSI site and a page reload.
  def verification_code
    session[:rsi_verify_code] ||= "CITADEL-#{SecureRandom.alphanumeric(6).upcase}"
  end

  def failure_message(reason, handle)
    case reason
    when :not_found
      "No RSI citizen named \"#{handle}\" was found. Check the spelling of your handle (not your display name)."
    when :code_missing
      "The code isn't in #{handle}'s RSI bio yet. Save your profile on the RSI site, wait a few seconds, then try again."
    else
      "The RSI website didn't answer. Wait a minute and try again."
    end
  end
end
