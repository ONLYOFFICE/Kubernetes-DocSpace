local mark = (ngx.var.arg_sid or ""):match("^(%x%x%x%x%x%x%x%x)%.")
if not mark then
    return
end

local port = {{ .Values.studio.containerPorts.app }}
local ttl = 5 -- seconds a worker keeps the pod addresses

-- Kept between requests, one per worker
local state = package.loaded.socket_io_state
if not state then
    state = { nameservers = {}, domain = "{{ include "docspace.namespace" . }}.svc.cluster.local", expires = 0, refreshed = 0 }
    for line in io.lines("/etc/resolv.conf") do
        local nameserver = line:match("^%s*nameserver%s+(%S+)")
        if nameserver then
            table.insert(state.nameservers, nameserver:find(":", 1, true) and "[" .. nameserver .. "]" or nameserver)
        end
        -- The cluster domain can differ from cluster.local
        for domain in (line:match("^%s*search%s+(.*)") or ""):gmatch("%S+") do
            if domain:find("{{ include "docspace.namespace" . }}.svc.", 1, true) == 1 then
                state.domain = domain
            end
        end
    end
    package.loaded.socket_io_state = state
end

-- The address as Studio writes it before it takes the MD5 for the mark: IPv4 as it is, IPv6 in the compressed form
-- of RFC 5952 (lower case, no leading zeros, the longest run of zero groups as "::")
local function canonical(address)
    if not address:find(":", 1, true) then
        return address
    end
    local head, tail = address:lower():match("^(.-)::(.*)$")
    local groups = {}
    local function add(part)
        for group in part:gmatch("[^:]+") do
            table.insert(groups, tonumber(group, 16))
        end
    end
    if head then
        add(head)
        local right = {}
        for group in tail:gmatch("[^:]+") do
            table.insert(right, tonumber(group, 16))
        end
        for _ = 1, 8 - #groups - #right do
            table.insert(groups, 0)
        end
        for _, group in ipairs(right) do
            table.insert(groups, group)
        end
    else
        add(address:lower())
    end
    local best_at, best_len, at, len = 0, 0, 0, 0
    for i = 1, 8 do
        if groups[i] == 0 then
            if len == 0 then at = i end
            len = len + 1
            if len > best_len then best_at, best_len = at, len end
        else
            len = 0
        end
    end
    local parts = {}
    for i = 1, 8 do
        parts[i] = string.format("%x", groups[i] or 0)
    end
    if best_len < 2 then
        return table.concat(parts, ":")
    end
    local left = table.concat(parts, ":", 1, best_at - 1)
    local right = table.concat(parts, ":", best_at + best_len, 8)
    return left .. "::" .. right
end

local function resolve()
    local resolver = require "resty.dns.resolver"
    local dns, err = resolver:new({ nameservers = state.nameservers, retrans = 2, timeout = 1000 })
    if not dns then
        return nil, err
    end

    for _, qtype in ipairs({ resolver.TYPE_A, resolver.TYPE_AAAA }) do
        local answers
        answers, err = dns:query("studio-headless." .. state.domain, { qtype = qtype })
        local found = {}
        for _, answer in ipairs(answers or {}) do
            if answer.address then
                table.insert(found, canonical(answer.address))
            end
        end
        if #found > 0 then
            return found
        end
        err = err or (answers and answers.errstr)
    end

    return nil, err or "no address"
end

local function refresh()
    state.refreshed = ngx.now()
    -- The other requests of the worker use the old addresses while this one asks the DNS server
    if state.addresses then
        state.expires = ngx.now() + ttl
    end
    local found, err = resolve()
    if found then
        state.addresses = found
    else
        ngx.log(ngx.ERR, "socket.io: cannot resolve the Studio pods: ", err)
    end
    state.expires = ngx.now() + ttl
end

local function find()
    for _, address in ipairs(state.addresses or {}) do
        if ngx.md5(address):sub(1, 8) == mark then
            return address
        end
    end
end

if state.expires <= ngx.now() then
    refresh()
end

local peer = find()
-- A pod that came after the last look: ask the DNS server again, at most once a second per worker
if not peer and ngx.now() - state.refreshed >= 1 then
    refresh()
    peer = find()
end

if peer then
    ngx.var.socket_io_upstream = (peer:find(":", 1, true) and "[" .. peer .. "]" or peer) .. ":" .. port
end
