require "net/http"


class RsiUser < ApplicationRecord
  class << self

    def authenticate(hash, user, rsi_name)
      rsi_auth(hash, user, rsi_name)
    end

    def write  
      load_with_watir
      #food_trucks
    end

def match
  
rsi_users = RsiUser.where.not(username:"")
matched_users = User.where(rsi_username: rsi_users.pluck(:username)).sort

  matched_users.each do |matched_user|

   # rsi_users.includes?(matched_user.username)
    rsi_user = rsi_users.find_by_username(matched_user.rsi_username)
    if matched_user.username == rsi_user.username
      user_type = org_user_type_match(rsi_user)
  matched_user.update(org_title: rsi_user.title, user_type: user_type )
    end
  end
  
#gets all users, and matches with rsi user
#updates user with rsi_user data

end

def org_user_type_match(rsi_user)  
  org_title = rsi_user.title
  case org_title
    when 'Board Member'
      user_type = 12
      if rsi_user.username == "Seggellion"
        user_type = 0
      end
      #discord_user_check(discord_user, 'Board Member')
    when 'Executive'
      user_type = 15
  #    discord_user_check(discord_user, 'Executive')
    when 'Partner'
      user_type = 20
  #    discord_user_check(discord_user, 'Partner')
    when 'Flight Crew'
      user_type = 25
   #   discord_user_check(discord_user, 'Flight Crew')
    when 'Worker-Owner'
      user_type = 30
   #   discord_user_check(discord_user, 'Worker-Owner')
    when 'Member-Owner'
      user_type = 42
   #   discord_user_check(discord_user, 'Member-Owner')
    else
     user_title = 'Plus'
      user_type = 100
      #   discord_user_check(discord_user, 'Altama Plus')
    end
 

end

def discord_user_check(discord_user,role_name)
  if discord_user.role != 'Member Owner'
    user_error = 'Role Mismatch'
  end
end

    # Proves an RSI handle belongs to someone: `code` must appear in the bio of that citizen's
    # dossier on robertsspaceindustries.com. Used by the desktop RSI Activate app (rsi_auth) and
    # the shareable /verify_rsi page. Returns { verified: true, handle: "AsSpelledOnRsi" } or
    # { verified: false, reason: :not_found | :code_missing | :unreachable }.
    def bio_proof(handle, code)
      handle = handle.to_s.strip
      return { verified: false, reason: :not_found } unless Codex::RsiHandle.valid_format?(handle)
      return { verified: false, reason: :code_missing } if code.blank?

      html = fetch_dossier(handle)
      return { verified: false, reason: :unreachable } if html.nil?
      return { verified: false, reason: :not_found } if html == :not_found

      doc = Nokogiri::HTML(html)
      entry = doc.css(".info .entry").find { |e| e.at_css(".label")&.text.to_s.strip == "Handle name" }
      found = (entry&.at_css("strong.value") || doc.css("strong.value")[2])&.text.to_s.strip
      return { verified: false, reason: :not_found } unless found.present? && found.casecmp?(handle)

      bio = doc.at_css(".bio .value")&.text.to_s
      return { verified: false, handle: found, reason: :code_missing } unless bio.include?(code)

      { verified: true, handle: found }
    end

    private

    # The citizen dossier page's HTML, :not_found for a 404, nil when RSI can't be reached.
    def fetch_dossier(handle, redirects = 3)
      uri = URI.parse("https://robertsspaceindustries.com/en/citizens/#{handle}")
      loop do
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 8, read_timeout: 8) do |http|
          http.get(uri.request_uri, "User-Agent" => "Mozilla/5.0 (Altama Citadel)")
        end
        case response
        when Net::HTTPSuccess then return response.body
        when Net::HTTPNotFound then return :not_found
        when Net::HTTPRedirection
          return nil if (redirects -= 1).negative?
          uri = URI.join(uri.to_s, response["location"])
        else return nil
        end
      end
    rescue StandardError => e
      Rails.logger.warn("[RsiUser] dossier fetch failed for #{handle}: #{e.class}: #{e.message}")
      nil
    end

    URL = "https://robertsspaceindustries.com/orgs/ALTAMA/members"

    def food_trucks
      @@food_trucks ||= load_from_document
    end


    def rsi_auth(hash, user, rsi_name)
      user = User.find_by_id(user)
      verified = nil
      if user && bio_proof(rsi_name, hash)[:verified]
        verified = true
        rsi_user = RsiUser.find_by(username: rsi_name)
        discord_user = DiscordUser.find_by(username: user.username)
        user_error = nil
        if rsi_user && discord_user
        user_title = rsi_user.title
        case rsi_user.title
        when 'Board Member'
          user_type = 10
          if discord_user.role != 'Board Member'
            user_error = 'Role Mismatch'
          end
        when 'Executive'
          user_type = 15
          if discord_user.role != 'Executive'
            user_error = 'Role Mismatch'
          end
        when 'Partner'
          user_type = 20
          if discord_user.role != 'Partner'
            user_error = 'Role Mismatch'
          end
        when 'Flight Crew'
          user_type = 25
          if discord_user.role != 'Flight Crew'
            user_error = 'Role Mismatch'
          end
        when 'Worker-Owner'
          user_type = 30
          if discord_user.role != 'Worker Owner'
            user_error = 'Role Mismatch'
          end
        when 'Member-Owner'
          user_type = 42
          if discord_user.role != 'Member Owner'
            user_error = 'Role Mismatch'
          end
        else
          user_title = 'Plus'
          user_type = 100
          if discord_user.role != 'Altama Plus'
            user_error = 'Role Mismatch'
          end
        end
      else
        user_title = 'Plus'
        user_type = 100

      end
      
        user.update(rsi_verify: verified, rsi_username: rsi_name, 
        user_type: user_type, error: user_error, org_title: user_title)
       


      else
        return false

      end
  
    end


    # no idea what this is
    def wait_for_content(browser, selector)
      html_doc = Nokogiri::HTML.parse(browser.html)

      return if (html_doc.css(selector).first)

      sleep(5)

      # May want to have a limit here so it doesn't spin forever
     # redo
    end


    def load_with_watir
      RsiUser.destroy_all
      args = ['--disable-dev-shm-usage', '--headless']
      browser = Watir::Browser.new :chrome, options: {args: args}
      browser.goto(URL)

      browser.ul(id: 'members-data').wait_until(&:present?)
      target = browser.lis(class: 'member-item').last
      target.scroll.to


       sleep 1
       target2 = browser.div(:id => 'organization')
       target2.scroll.to

       sleep 1
       target3 = browser.lis(:class => 'member-item').last
       target3.scroll.to
       
       sleep 1
       target2 = browser.div(:id => 'organization')
       target2.scroll.to

       sleep 1
       target3 = browser.lis(:class => 'member-item').last
       target3.scroll.to

       sleep 1
       target2 = browser.div(:id => 'organization')
       target2.scroll.to

       sleep 1
       target3 = browser.lis(:class => 'member-item').last
       target3.scroll.to

       sleep 1


      parser =  Nokogiri::HTML.parse(browser.html)
    parser.css('a.membercard').each do |row|
      name = row.css('span.nick').text
      title = row.css('span.rank').text
      link = row.css('td.tod').text


unless name.blank?
      RsiUser.create(username: name, title: title, link: link)
end
     # RsiUser.new(name, title, link)
     
    end

     # b.select_list(:id => 'entry_1').wait_until_present
     # b.text_field(:id => 'entry_0').when_present.set 'your name'
    #  b.button(:value => 'Submit').click
    #  b.button(:value => 'Submit').wait_while_present
     # Watir::Wait.until { b.text.include? 'Thank you' }


# if b._css('.membercard .name').text == "Seggellion"

    end


    def load_from_document
        result = []

        
        style = doc.styles

        style['height'] = '0px'
        style['color']  = nil
        doc.styles = style

        doc.css('a.membercard').each do |row|
          name = row.css('span.name').text
          title = row.css('span.rank').text
          link = row.css('td.tod').text
  
  
          RsiUser.create(name: name, title: title, link: link)
         # RsiUser.new(name, title, link)
          
        end
  
        result
      end

    def doc
      Nokogiri::HTML(URI.open(URL).read)
    end
  end
end
