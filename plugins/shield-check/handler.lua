local http  = require "resty.http"
local cjson = require "cjson"

local ShieldCheckHandler = {
  PRIORITY = 1000,
  VERSION  = "1.0.0",
}

function ShieldCheckHandler:access(conf)
  local httpc = http.new()
  httpc:set_timeouts(conf.connect_timeout, conf.connect_timeout, conf.connect_timeout)

  local payload = cjson.encode({
    requestId   = kong.request.get_header("x-request-id")   or "",
    userId      = kong.request.get_header("x-user-id")      or "",
    deviceId    = kong.request.get_header("x-device-id")    or "",
    ipAddress   = kong.client.get_ip(),
    action      = kong.request.get_path(),
    amount      = tonumber(kong.request.get_header("x-amount")) or 0,
    receiverVpa = kong.request.get_header("x-receiver-vpa") or "",
  })

  local res, err = httpc:request_uri(conf.shield_url, {
    method  = "POST",
    body    = payload,
    headers = { ["Content-Type"] = "application/json" },
  })

  if err or not res then
    kong.log.err("Shield unreachable: ", err)
    if conf.fail_closed then
      return kong.response.exit(503, { error = "Service temporarily unavailable" })
    end
    return
  end

  if res.status < 200 or res.status >= 300 then
    kong.log.err("Shield returned HTTP ", res.status)
    if conf.fail_closed then
      return kong.response.exit(503, { error = "Service temporarily unavailable" })
    end
    return
  end

  local ok, decision = pcall(cjson.decode, res.body)
  if not ok then
    kong.log.err("Shield returned invalid JSON")
    if conf.fail_closed then
      return kong.response.exit(503, { error = "Service temporarily unavailable" })
    end
    return
  end

  if decision.decision == "BLOCK" then
    return kong.response.exit(403, {
      error  = "Transaction blocked",
      reason = decision.reason or "",
    })
  end

  if decision.decision == "REVIEW" then
    return kong.response.exit(202, { message = "Transaction flagged for review" })
  end

  -- ALLOW — pass risk score to upstream
  kong.service.request.set_header("X-Risk-Score", tostring(decision.riskScore))
end

return ShieldCheckHandler
