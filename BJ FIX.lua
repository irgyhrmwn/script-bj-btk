	-- M_SBET_GEMS_7 + AGL PATCH | 1 AGL (8470) = 100 BGL = 1000000 WL | /dagl BARU
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 1 OF 20)
-- ==========================================
-- STATUS WARNA UI DEFAULT (Dapat diubah instan melalui tombol preset)
_G.ui_border_color = "112,86,191,255"
_G.ui_bg_color     = "43,34,74,200"
_G.ui_text_color   = "`9"
local local_tax, dropM = 5, false
local autoPut = false -- Auto put global (aktif untuk /take DAN /win sekaligus via /put)
-- INTEGRASI FITUR GEMS BARU
local gemState = { lastTotal = {}, lastCollectedGems = nil }
local featureState = { cgemsEnabled = true } -- Set true agar otomatis aktif

-- Fungsi pembantu format angka (jika belum ada)
local function formatGemAmount(amount)
    return tostring(amount):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end
local autoPutTake = false -- Auto put saat /take selesai (/put1)
local autoPutWin  = false -- Auto put saat /win drop selesai (/put2)
local autoConvert = false -- FITUR BARU: Auto convert terus-menerus saat aktif
local gameMode = "BJ" -- "BJ" atau "BTK"
local cg1, cg2, amt, jatuh, bgl, dl, wl = 0, 0, 0, 0, 0, 0, 0
-- AGL BARU: 1 AGL (8470) = 100 BGL = 1.000.000 WL
local ID_AGL, ID_BGL, ID_DL, ID_WL = 8470, 7188, 1796, 242
local AGL_TO_WL = 1000000
local waitingChandPos = nil -- Variabel penunggu status punch untuk set posisi chand
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 2 OF 20)
-- ==========================================
local pos = {
    box1 = {x = nil, y = nil},
    box2 = {x = nil, y = nil},
    back = {x = nil, y = nil},
    win1 = {x = nil, y = nil},
    win2 = {x = nil, y = nil},
    sbet = {x = nil, y = nil}, -- BARU: Menyimpan ubin profit tax owner
    kiri = {}, 
    kanan = {}
}
local activeWinPos = nil
local activeWinSide = nil -- Menyimpan sisi pemenang ("LEFT" or "RIGHT")
if not tile then
    tile = { pos1 = {}, pos2 = {} }
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 3 OF 20)
-- ==========================================
local function showOverlay(str)
    SendVariant({v1 = "OnTextOverlay", v2 = str})
end

local function pubChat(str)
    SendPacket(2, "action|input\n|text|" .. str)
end

-- FUNGI BARU UNTUK GELEMBUNG CHAT VISUAL DI ATAS KEPALA MURNI
local function headBubble(str)
    local localPlayer = GetLocal()
    if localPlayer and localPlayer.netID then
        SendVariant({
            v1 = "OnTalkBubble",
            v2 = localPlayer.netID,
            v3 = "`w" .. str
        })
    end
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 4 OF 20)
-- ==========================================
local function getMyTilePos()
    local me = GetLocal()
    if not me then return 0, 0 end
    return math.floor(me.posX / 32), math.floor(me.posY / 32)
end

-- ==========================================
-- GREEN BOX VISUAL (muncul beberapa detik)
-- ==========================================
local GB = { enabled = true, token = 0, duration = 3000 } -- duration dalam ms

-- Hapus visual setelah beberapa detik (hanya jika tidak ada greenBox yang lebih baru)
function GB.clear(token)
    runThread(function()
        Sleep(GB.duration)
        if token ~= GB.token then return end
        pcall(function()
            SendPacketRaw(true, { type = 38, netid = 0 })
        end)
    end)
end

local function greenBox(x, y)
    if not GB.enabled then return end
    x = math.floor(tonumber(x) or -1)
    y = math.floor(tonumber(y) or -1)
    if x < 0 or y < 0 then return false end

    local encoded = tonumber(string.format("%02d%02d", y, x))
    if not encoded then return false end

    GB.token = GB.token + 1
    local token = GB.token

    local ok = pcall(function()
        SendPacketRaw(true, {
            type = 38,
            netid = encoded
        })
    end)

    if ok then
        GB.clear(token)
    end

    return ok
end

-- Helper: tampilkan greenBox dari tabel pos {x=, y=}
local function greenBoxPos(p)
    if p and p.x and p.y then return greenBox(p.x, p.y) end
    return false
end

local function setPosHere(key, label, index)
    local px, py = getMyTilePos()
    if index then
        if not pos[key] then pos[key] = {} end
        pos[key][tonumber(index)] = {x = px, y = py}
    else
        pos[key] = {x = px, y = py}
    end
    greenBox(px, py) -- visual untuk /bk dan setpos lain
    showOverlay("`9Pos `2" .. label .. " `9DONE!")
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 5 OF 20)
-- ==========================================
function getItem(id)
    local inv = GetInventory()
    if not inv then return 0 end
    for _, item in pairs(inv) do
        if item.id == id then
            return item.amount
        end
    end
    return 0
end
-- =====================================================================
-- SCRIPT BJ / BTK - HERGI (PART 6 OF 20) - SILENT CONVERT SYSTEM
-- =====================================================================
function useWL()
    SendPacketRaw(false, {type = 10, value = 242})
end

function convertDLtoBGL()
    -- Mengirimkan instruksi klik tombol gabung secara instan tanpa memunculkan visual dialog di layar
    SendPacket(2, "action|dialog_return\ndialog_name|3898\nbuttonClicked|chc2_2_1")
end
function convertBGLtoAGL()
    SendPacket(2, "action|dialog_return\ndialog_name|info_box\nbuttonClicked|make_agl")
end
function useAGL() SendPacketRaw(false, {type = 10, value = 8470}) end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 7 OF 20) - FIXED MURNI SGL DOWN
-- ==========================================
local function formatLocks(totalWls)
    totalWls = totalWls or 0
    local a = math.floor(totalWls / 1000000)
    local b = math.floor((totalWls % 1000000) / 10000)
    local d = math.floor((totalWls % 10000) / 100)
    local w = totalWls % 100
    local parts = {}
    if a > 0 then table.insert(parts, a .. " AGL") end
    if b > 0 then table.insert(parts, b .. " BGL") end
    if d > 0 then table.insert(parts, d .. " DL") end
    if w > 0 or (#parts == 0) then table.insert(parts, w .. " WL") end
    return table.concat(parts, " ")
end
local function splitLocks(totalWls)
    totalWls = totalWls or 0
    return math.floor(totalWls / 1000000), math.floor((totalWls % 1000000) / 10000), math.floor((totalWls % 10000) / 100), totalWls % 100
end
local function totalWlInBag()
    return (getItem(8470) * 1000000) + (getItem(7188) * 10000) + (getItem(1796) * 100) + getItem(242)
end

local function processConvertWithDelay()
    local maxLoop = 15 
    local count = 0

    -- 1. WL ke DL
    while getItem(242) >= 100 and count < maxLoop do
        useWL()
        Sleep(300)
        count = count + 1
    end

    -- 2. DL ke BGL
    count = 0
    while getItem(1796) >= 100 and count < maxLoop do
        convertDLtoBGL()
        Sleep(350)
        count = count + 1
    end
end
-- =====================================================================
-- SCRIPT BJ / BTK - HERGI (PART 9 OF 20) - ANTI CRASH & SUPER AGRESIF TAKE
-- =====================================================================
local function collectFromTile(p)
    if not p or not p.x or not p.y then return 0 end
    
    local collected = 0
    local objList = GetObjectList()
    if not objList then return 0 end

    -- Ambil semua objek yang berada di ubin koordinat target
    for _, o in pairs(objList) do
        local ox = math.floor(o.posX / 32)
        local oy = math.floor(o.posY / 32)
        
        if ox == p.x and oy == p.y then
            -- Kirim paket ambil barang
            SendPacketRaw(false, {type = 11, value = o.id, x = o.posX, y = o.posY})

            if o.itemid == 8470 then collected = collected + (o.amount * 1000000)
            elseif o.itemid == 7188 then collected = collected + (o.amount * 10000)
            elseif o.itemid == 1796 then collected = collected + (o.amount * 100)
            elseif o.itemid == 242 then collected = collected + o.amount end
            
            Sleep(30) -- Dipercepat dari 80ms supaya sedotan super kilat
        end
    end
    return collected
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 10 OF 20)
-- ==========================================
local function checkBet(p)
    if not p or not p.x or not p.y then return 0 end
    local total = 0
    local objList = GetObjectList()
    if not objList then return 0 end

    for _, o in pairs(objList) do
        local ox = math.floor(o.posX / 32)
        local oy = math.floor(o.posY / 32)
        if ox == p.x and oy == p.y then
            if o.itemid == 8470 then total = total + (o.amount * 1000000)
            elseif o.itemid == 7188 then total = total + (o.amount * 10000)
            elseif o.itemid == 1796 then total = total + (o.amount * 100)
            elseif o.itemid == 242 then total = total + o.amount end
        end
    end
    return total
end
-- =====================================================================
-- SCRIPT BJ / BTK - HERGI - (PART 11 OF 20) PUT CHAND WITH FINDPATH
-- =====================================================================
local function placeChandAt(targetPos)
    if not targetPos or not targetPos.x or not targetPos.y then return end
    
    -- Cek ketersediaan di tas (Prioritas Chandelier 340, Alternatif Remote Magplant 5640)
    local activeChandId = nil
    if getItem(340) > 0 then
        activeChandId = 340
    elseif getItem(5640) > 0 then
        activeChandId = 5640
    end
    
    -- Jika kedua item tidak ada di dalam tas, batalkan sequence petak ini
    if not activeChandId then return end

    -- Jika menggunakan Chandelier biasa (340), cek apakah di lantai sudah terpasang agar hemat item
    if activeChandId == 340 then
        local tileData = GetTile(targetPos.x, targetPos.y)
        if tileData and tileData.fg == 340 then
            return -- Sudah ada chandelier terpasang, skip!
        end
    end

    -- [MENGGUNAKAN FINDPATH MENUJU KOORDINAT TARGET]
    -- Karakter akan berjalan ke ubin target terlebih dahulu
    FindPath(targetPos.x, targetPos.y)
    Sleep(150) -- Jeda waktu agar karakter selesai berjalan ke tujuan

    -- Kirim paket ketukan ubin setelah sampai di lokasi menggunakan FindPath
    SendPacketRaw(false, {
        type = 3,
        value = activeChandId, 
        x = targetPos.x * 32,
        y = targetPos.y * 32,
        px = targetPos.x,
        py = targetPos.y
    })
    Sleep(80) -- Jeda antar pasang disesuaikan agar pergerakan FindPath lebih stabil
end

local function executePutChandSequence()
    -- Validasi tas: pastikan membawa Balok Chand (340) or Remote Magplant (5640)
    if getItem(340) <= 0 and getItem(5640) <= 0 then return end

    -- Ambil koordinat awal (standby) sebelum mulai jalan berkeliling pasang chand
    local startX, startY = getMyTilePos()

    -- Mulai berkeliling memasang chandelier ke ubin kiri
    for i = 1, #pos.kiri do
        if pos.kiri[i] then placeChandAt(pos.kiri[i]) end
    end
    
    -- Lanjut berkeliling memasang chandelier ke ubin kanan
    for i = 1, #pos.kanan do
        if pos.kanan[i] then placeChandAt(pos.kanan[i]) end
    end

    -- [KEMBALI KE POSISI AWAL / STANDBY SELESAI PUTCHAND]
    -- Jika posisi 'back' sudah diset, prioritaskan kembali ke sana. Jika belum, kembali ke titik awal saat fungsi dipicu.
    if pos.back and pos.back.x and pos.back.y then
        FindPath(pos.back.x, pos.back.y)
    else
        FindPath(startX, startY)
    end
    Sleep(150)
end
-- =====================================================================
-- SCRIPT BJ / BTK - HERGI (PART 12 OF 20) - IDE USER: CONVERT DI BOX2 BARU BALIK BK
-- =====================================================================
local function runSequentialTake(totalBetScan, betL, betR)
    -- 1. KUNCI NOMINAL SECARA LOKAL
    local local_amt = totalBetScan
    local local_jatuh = local_amt - math.floor(local_amt * local_tax / 100)
    local total_pajak = local_amt - local_jatuh
    
    _G.pajak_game_terakhir = total_pajak
    _G.jatuh_game_terakhir = local_jatuh
    amt = local_amt
    jatuh = local_jatuh
    
    local strBetL = formatLocks(betL)
    local strBetR = formatLocks(betR)
    local strWin = formatLocks(local_jatuh)
    local strPajak = formatLocks(total_pajak)
    local keuntunganBersih = local_amt - local_jatuh
    local strUntung = formatLocks(keuntunganBersih)

    LogToConsole("`9[HERGI] `bTOTAL WIN: `2" .. strWin)
    
    -- OVERLAY SESUAI FOTO DENGAN TAMBAHAN TOTAL TAX (TANPA HEADBUBBLE)
    local statusBet = (betL == betR) and "Both Bets Equal" or "Bets Not Equal"
    local strOverlay = "`w" .. statusBet .. "\n" ..
                       "`wpos1: `#" .. strBetL .. "\n" ..
                       "`wpos2: `#" .. strBetR .. "\n" ..
                       "`w" .. local_tax .. "% Tax\n" ..
                       "`wTotal Tax: `4" .. strPajak .. "\n" ..
                       "`wAmount To Drop: `q" .. strWin
    showOverlay(strOverlay)
    Sleep(200)

    -- [FASE 1: PENGAMBILAN AWAL BOX 1]
    if pos.box1 and pos.box1.x and pos.box1.y then 
        SendPacketRaw(false, {type = 0, x = pos.box1.x * 32, y = pos.box1.y * 32, state = 0})
        Sleep(40)
        collectFromTile(pos.box1)
    end
    
    -- [FASE 2: PENGAMBILAN AWAL BOX 2]
    if pos.box2 and pos.box2.x and pos.box2.y then 
        SendPacketRaw(false, {type = 0, x = pos.box2.x * 32, y = pos.box2.y * 32, state = 0})
        Sleep(40)
        collectFromTile(pos.box2)
    end

    -- [FASE 4: PEMBERSIHAN BRUTAL BOX 2 (DAN BOX 1 JIKA ADA SISA)]
    local brutalLoop = 0
    while brutalLoop < 12 do
        local sisaBox1 = checkBet(pos.box1) > 0
        local sisaBox2 = checkBet(pos.box2) > 0
        
        if not sisaBox1 and not sisaBox2 then
            break
        end
        
        if sisaBox1 then 
            SendPacketRaw(false, {type = 0, x = pos.box1.x * 32, y = pos.box1.y * 32, state = 0})
            Sleep(30)
            collectFromTile(pos.box1)
        end
        
        if sisaBox2 then 
            SendPacketRaw(false, {type = 0, x = pos.box2.x * 32, y = pos.box2.y * 32, state = 0})
            Sleep(30)
            collectFromTile(pos.box2)
        end
        
        if brutalLoop == 5 then
            processConvertWithDelay()
            Sleep(80)
        end
        
        Sleep(40)
        brutalLoop = brutalLoop + 1
    end

    -- [FASE 5: JIKA SUDAH BERSIH TOTAL, BARU MUNDUR KE POSISI STANDBY (BK)]
    if pos.back and pos.back.x and pos.back.y then
        SendPacketRaw(false, {type = 0, x = pos.back.x * 32, y = pos.back.y * 32, state = 0})
        Sleep(100)
    end

    -- [FASE 6: CONVERT AKHIR & AUTO PUT CHAND LAINNYA]
    processConvertWithDelay()
    Sleep(80)

    if autoPut or autoPutTake then
        executePutChandSequence()
        Sleep(80)
        if pos.back and pos.back.x and pos.back.y then
            SendPacketRaw(false, {type = 0, x = pos.back.x * 32, y = pos.back.y * 32, state = 0})
            Sleep(80)
        end
    end

    Sleep(40)
    local strRangkuman = "`w[ TAX : `c" .. local_tax .. "% `w] [ `c" .. strUntung .. " `w]"
    LogToConsole(strRangkuman)
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 13 OF 20)
-- ==========================================
local function useItemRaw(id)
    SendPacketRaw(false, {type = 10, value = id})
end

local function dropItemGL(id, count)
    if count <= 0 then return end
    SendPacket(2, "action|dialog_return\ndialog_name|drop_item\nitemID|" .. id .. "|\ncount|" .. count .. "\n")
end

local function balanceLocks(targetAgl, targetBgl, targetDl, targetWl)
    if targetWl == nil and targetDl ~= nil then targetWl = targetDl; targetDl = targetBgl; targetBgl = targetAgl; targetAgl = 0 end
    if targetWl == nil then targetWl = 0 end
    targetAgl = targetAgl or 0
    targetBgl = targetBgl or 0
    targetDl  = targetDl or 0
    targetWl  = targetWl or 0

    local limit = 0
    -- Diturunkan ke 15 agar tidak terjadi spam berlebih jika koin memang habis
    local maxCheck = 15 
    
    -- =================================================================
    -- JALUR 1: GABUNG KE ATAS (CONVERT UP) - PER 100 DL (1 BGL)
    -- =================================================================
    -- Setiap perulangan hanya menggabungkan 100 DL menjadi 1 BGL secara bertahap
    limit = 0
    while getItem(7188) < targetBgl and getItem(1796) >= 100 and limit < maxCheck do
        convertDLtoBGL() -- Klik tombol gabung dialog 1x (Memproses 100 DL)
        Sleep(450)       -- Jeda aman dinaikkan ke 450ms agar server membaca data tas terbaru
        limit = limit + 1
    end

    -- =================================================================
    -- JALUR 2: PECAH KE BAWAH (CONVERT DOWN) - PER 1 BLOCK (100 KOIN BAWAHNYA)
    -- =================================================================
    -- [PRE-PECAH] Kalau butuh DL/WL tapi BGL kosong, pecah AGL dulu jadi BGL
    limit = 0
    while (getItem(1796) < targetDl or getItem(242) < targetWl) and getItem(7188) == 0 and getItem(8470) > 0 and limit < maxCheck do
        useItemRaw(8470)
        Sleep(400)
        limit = limit + 1
    end
    -- [BGL KE DL] Memecah 1 BGL menjadi 100 DL seperlunya (per 1 block)
    limit = 0
    while getItem(1796) < targetDl and getItem(7188) > 0 and limit < maxCheck do
        useItemRaw(7188) -- Klik gunakan 1 BGL (Pecah jadi 100 DL)
        Sleep(400)       -- Jeda 400ms per klik agar pecahan mendarat sempurna di tas
        limit = limit + 1
    end
    
    -- [AGL KE BGL] Pecah 1 AGL jadi 100 BGL seperlunya
    limit = 0
    while getItem(7188) < targetBgl and getItem(8470) > 0 and limit < maxCheck do
        useItemRaw(8470)
        Sleep(400)
        limit = limit + 1
    end
    -- [BGL KE AGL] Gabung 100 BGL jadi 1 AGL
    limit = 0
    while getItem(8470) < targetAgl and getItem(7188) >= 100 and limit < maxCheck do
        convertBGLtoAGL()
        Sleep(450)
        limit = limit + 1
    end
    -- [PRE-PECAH] Kalau butuh WL tapi DL kosong, pecah BGL dulu jadi DL
    limit = 0
    while getItem(242) < targetWl and getItem(1796) == 0 and getItem(7188) > 0 and limit < maxCheck do
        useItemRaw(7188)
        Sleep(400)
        limit = limit + 1
    end
    -- [DL KE WL] Memecah 1 DL menjadi 100 WL seperlunya (per 1 block)
    limit = 0
    while getItem(242) < targetWl and getItem(1796) > 0 and limit < maxCheck do
        useItemRaw(1796) -- Klik gunakan 1 DL (Pecah jadi 100 WL)
        Sleep(400)       -- Jeda 400ms per klik
        limit = limit + 1
    end
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 14 OF 20)
-- ==========================================
local function countSideTotal(posTable)
    if not posTable then return 0 end
    local sideTotal = 0
    local objList = GetObjectList()
    if not objList then return 0 end

    for _, p in ipairs(posTable) do
        if p and p.x and p.y then
            for _, o in pairs(objList) do
                if o.itemid == 112 then
                    local ox = math.floor(o.posX / 32)
                    local oy = math.floor(o.posY / 32)
                    if ox == p.x and oy == p.y then
                        sideTotal = sideTotal + o.amount
                    end
                end
            end
        end
    end
    return sideTotal
end
-- ==========================================
-- SCRIPT BJ / BTK - HERGI (PART 15 OF 20)
-- ==========================================
local function determineWinnerBJ(g1, g2)
    if g1 == 21 and g2 == 21 then return "TIE" end
    if g1 == 21 then return "LEFT" end
    if g2 == 21 then return "RIGHT" end
    if g1 == g2 then return "TIE" end

    local bust1 = g1 > 21
    local bust2 = g2 > 21

    if bust1 and bust2 then
        if g1 < g2 then return "LEFT" else return "RIGHT" end
    end
    if bust1 and not bust2 then return "RIGHT" end
    if not bust1 and bust2 then return "LEFT" end

    if g1 > g2 then return "LEFT" else return "RIGHT" end
end
-- =====================================================================
-- FUNGI BARU: /GEMS UNTUK PUT CHAND KELILING DI UBIN SH1 DAN SH2
-- =====================================================================
local function placeChandAtGemsTile(targetPos)
    if not targetPos or not targetPos.x or not targetPos.y then return end
    
    local activeChandId = nil
    if getItem(340) > 0 then
        activeChandId = 340
    elseif getItem(5640) > 0 then
        activeChandId = 5640
    end
    
    if not activeChandId then return end

    FindPath(targetPos.x, targetPos.y)
    Sleep(150)

    SendPacketRaw(false, {
        type = 3,
        value = activeChandId, 
        x = targetPos.x * 32,
        y = targetPos.y * 32,
        px = targetPos.x,
        py = targetPos.y
    })
    Sleep(120)
end

local function executeGemsPutChandSequence()
    -- Validasi tas: pastikan membawa Balok Chand (340) atau Remote Magplant (5640)
    if getItem(340) <= 0 and getItem(5640) <= 0 then 
        showOverlay("`4[GEMS] Tidak ada Chand (340/5640) di tas!")
        return 
    end

    -- Ambil koordinat awal (standby) sebelum mulai jalan berkeliling pasang chand
    local startX, startY = getMyTilePos()

    -- Mulai berkeliling memasang chandelier ke ubin gems kiri (sh1)
    for i = 1, #pos.kiri do
        if pos.kiri[i] then placeChandAtGemsTile(pos.kiri[i]) end
    end
    
    -- Lanjut berkeliling memasang chandelier ke ubin gems kanan (sh2)
    for i = 1, #pos.kanan do
        if pos.kanan[i] then placeChandAtGemsTile(pos.kanan[i]) end
    end

    -- [KEMBALI KE POSISI AWAL / STANDBY SELESAI PUTCHAND]
    if pos.back and pos.back.x and pos.back.y then
        FindPath(pos.back.x, pos.back.y)
    else
        FindPath(startX, startY)
    end
    Sleep(150)
    
    showOverlay("`2[GEMS] Put Chand Done!")
end

-- =====================================================================
-- SCRIPT BJ / BTK - HERGI (PART 16 OF 20) - MURNI CEK GEMS AWAL
-- =====================================================================
local function takeGems()
    Sleep(50)

    -- 1. Hitung total gems di ubin kiri dan kanan
    cg1 = countSideTotal(pos.kiri)
    cg2 = countSideTotal(pos.kanan)

    -- 2. Tentukan Pemenang Berdasarkan Mode Game
    local winner = "TIE"
    if gameMode == "BJ" then
        winner = determineWinnerBJ(cg1, cg2)
    else
        -- LOGIKA MODE BTK / TERTINGGI (Murni angka terbesar yang menang)
        if cg1 > cg2 then
            winner = "LEFT"
        elseif cg2 > cg1 then
            winner = "RIGHT"
        else
            winner = "TIE"
        end
    end

    -- 3. Tampilkan Hasil ke Publik Menggunakan PUBCHAT MURNI
    if winner == "LEFT" then
        pubChat("`0[`2LEFT`0] `2" .. cg1 .. " (gems) `0// `0[`4RIGHT`0] `4" .. cg2 .. " (gems)")
        showOverlay("`9Pos Left `2WIN!")
        _G.pemenang_game_terakhir = "LEFT"
    elseif winner == "RIGHT" then
        pubChat("`0[`4LEFT`0] `4" .. cg1 .. " (gems) `0// `0[`2RIGHT`0] `2" .. cg2 .. " (gems)")
        showOverlay("`9Pos Right `2WIN!")
        _G.pemenang_game_terakhir = "RIGHT"
    else
        pubChat("`0[`bLEFT`0] `b" .. cg1 .. " (gems) `0// `0[`bRIGHT`0] `b" .. cg2 .. " (gems)")
        showOverlay("`9Nothing Winner `4TIE!")
        _G.pemenang_game_terakhir = "TIE"
    end
end
-- =====================================================================
-- SCRIPT BJ / BTK - HERGI - FUNGSI DROP ARAH (BYPASS SOLID / NO BLOCKED)
-- =====================================================================
function dropright(x, y)
    local localPlayer = GetLocal()
    if not localPlayer then return nil end

    local myX = localPlayer.posX // 32
    local myY = localPlayer.posY // 32
    
    if math.abs(myX - x) > 8 or math.abs(myY - y) > 8 then
        showOverlay("`9[Not Found / Too Far]")
        return nil
    end

    -- Dikurangi 1 pada koordinat X agar saat terlempar ke kanan (state 32), lock mendarat pas di tengah tile target
    SendPacketRaw(false, { type = 0, x = x * 32, y = y * 32, state = 32 })
end

function dropleft(x, y)
    local localPlayer = GetLocal()
    if not localPlayer then return nil end

    local myX = localPlayer.posX // 32
    local myY = localPlayer.posY // 32
    
    if math.abs(myX - x) > 8 or math.abs(myY - y) > 8 then
        showOverlay("`9[Not Found / Too Far]")
        return nil
    end

    -- KEMBALI KE AWAL: Melempar jauh ke kiri (state = 48)
    SendPacketRaw(false, { type = 0, x = x * 32, y = y * 32, state = 48 })
end

local function executeDrop(targetPos, side)
    local nominalJatuh = jatuh
    
    -- Proteksi darurat jika memori game kosong
    if (not nominalJatuh or nominalJatuh <= 0) and _G.jatuh_game_terakhir and _G.jatuh_game_terakhir > 0 then
        nominalJatuh = _G.jatuh_game_terakhir
    end

    if not nominalJatuh or nominalJatuh <= 0 then
        headBubble("`4[ERROR] Nominal Game Kosong!")
        return
    end

    if not targetPos or not targetPos.x or not targetPos.y then
        headBubble("`4[ERROR] Koordinat Ubin Drop Win Belum Diset!")
        return
    end

    runThread(function()
        -- 1. Kunci arah hadap jarak jauh ke ubin target pemenang (LEFT = 48, RIGHT = 32)
        local faceState = (side == "LEFT") and 48 or 32
        SendPacketRaw(false, { type = 0, x = targetPos.x * 32, y = targetPos.y * 32, state = faceState })
        Sleep(50) 

        local totalWls = nominalJatuh
        
        local c_agl, c_bgl, c_dl, c_wl = splitLocks(totalWls)
        
        balanceLocks(c_agl, c_bgl, c_dl, c_wl)
        Sleep(80) 
        
        headBubble("`9[HERGI] `0DROP WIN `c" .. formatLocks(totalWls))
        
        local drops = { {id = 8470, count = c_agl}, {id = 7188, count = c_bgl}, {id = 1796, count = c_dl}, {id = 242, count = c_wl} }
        for _, d in ipairs(drops) do 
            if d.count > 0 then 
                -- Tetap kunci arah hadap saat melempar koin
                SendPacketRaw(false, { type = 0, x = targetPos.x * 32, y = targetPos.y * 32, state = faceState })
                Sleep(20)
                dropItemGL(d.id, d.count) 
                Sleep(80) 
            end 
        end

        -- 3. Fitur otomatis pasang chandelier setelah selesai drop bawaan script Anda
        if autoPut or autoPutWin then
            executePutChandSequence()
            Sleep(50)
        end
    end)
end

local function runInventorySplit()
    runThread(function()
        showOverlay("`9Menghitung isi tas...")
        
        -- Ambil jumlah koin fisik murni 3 tingkat
        local tasBgl = getItem(7188)
        local tasDl  = getItem(1796)
        local tasWl  = getItem(242)
        
        -- Hitung total kekayaan dalam satuan WL murni
        local totalWlDiTas = (getItem(8470) * 1000000) + (tasBgl * 10000) + (tasDl * 100) + tasWl
        
        if totalWlDiTas <= 1 then
            showOverlay("`4Locks di tas kosong / terlalu sedikit!")
            return
        end
        
        -- Bagi dua isi tas
        local setengahIsiTas = math.floor(totalWlDiTas / 2)
        
        showOverlay("`9Memproses Split Tas...")
        
        -- Pecah nominal setengah tersebut ke pecahan masing-masing lock
        local c_agl, c_bgl, c_dl, c_wl = splitLocks(setengahIsiTas)

        -- Susun isi tas menggunakan alur balancing sistem baru
        balanceLocks(c_agl, c_bgl, c_dl, c_wl)
        Sleep(200)

        local strSplitDisplay = formatLocks(setengahIsiTas)

        -- Eksekusi fisik drop barang ke lantai
        local drops = {
            {id = 8470, count = c_agl},
            {id = 7188, count = c_bgl}, 
            {id = 1796, count = c_dl}, 
            {id = 242,  count = c_wl}
        }
        for _, d in ipairs(drops) do
            if d.count > 0 then 
                dropItemGL(d.id, d.count) 
                Sleep(350) 
            end
        end
        showOverlay("`2Split Done!")
    end)
end

-- =====================================================================
-- FITUR BARU: AUTO RUN FINDPATH & DROP PROFIT TAX (/DBET)
-- =====================================================================
local function executeDropProfitBet()
    local nominalUntung = 0
    if _G.pajak_game_terakhir and _G.pajak_game_terakhir > 0 then
        nominalUntung = _G.pajak_game_terakhir
    elseif amt and jatuh then
        nominalUntung = amt - jatuh
    end

    if nominalUntung <= 0 then
        headBubble("`4[ERROR] Keuntungan game terakhir kosong / 0!")
        return
    end

    if not pos.sbet or not pos.sbet.x or not pos.sbet.y then
        headBubble("`4[ERROR] Ubin Profit /sbet Belum Diset!")
        return
    end

    runThread(function()
        -- Memunculkan info awal sebelum jalan ke ubin profit
        FindPath(pos.sbet.x, pos.sbet.y)
        Sleep(400) -- Jeda aman jalan kaki sampai lokasi

        -- Perbaikan hitungan pecahan 3 tingkat (BGL, DL, WL)
        local p_agl, p_bgl, p_dl, p_wl = splitLocks(nominalUntung)

        -- Sinkronisasi 3 argumen agar fungsi balanceLocks tidak stuck/macet
        balanceLocks(p_agl, p_bgl, p_dl, p_wl)
        Sleep(300) 

        local drops = {
            {id = 8470, count = p_agl},
            {id = 7188, count = p_bgl},
            {id = 1796, count = p_dl},
            {id = 242,  count = p_wl}
        }

        for _, d in ipairs(drops) do
            if d.count > 0 then
                local sisaDrop = d.count
                while sisaDrop > 0 do
                    local dropNow = math.min(sisaDrop, 200)
                    dropItemGL(d.id, dropNow)
                    Sleep(200) -- Jeda aman agar koin 100% lolos anti-spam server
                    sisaDrop = sisaDrop - dropNow
                end
            end
        end

        -- Format teks nominal locks menjadi string pembacaan rapi
        local strUntung = formatLocks(nominalUntung)
        
        -- PENGGANTI OVERLAY: Muncul di atas kepala karakter saat sukses drop
        headBubble("[ Profit Tax Dropped: `c" .. strUntung .. "`w ]")
        LogToConsole("`9[HERGI] Sukses Drop Profit Tax: " .. strUntung)
        Sleep(200)

        -- Kembali ke posisi standby setelah selesai drop profit
        if pos.back and pos.back.x and pos.back.y then
            FindPath(pos.back.x, pos.back.y)
        end
    end)
end
-- =====================================================================
-- 1. PROXY PANEL UTAMA (TAMPILAN STATUS REAL-TIME & INSTANT THEME V2)
-- =====================================================================
local function openProxyMenu()
    local currentCvt   = (autoConvert == true) and "`2ON" or "`bOFF"
    local currentWin   = (autoPutWin == true) and "`2ON" or "`bOFF"
    local currentTax   = tostring(local_tax or 5) .. "%"

    -- DISINKRONISASI: Mengambil warna otomatis dari menu pengaturan warna
    local dialogStr = "set_border_color|" .. (_G.ui_border_color or "112,86,191,255") .. "\n" ..
                      "set_bg_color|" .. (_G.ui_bg_color or "43,34,74,200") .. "\n" ..
                      "set_default_color|" .. (_G.ui_text_color or "`9") .. "\n" ..
                      "add_quick_exit|\n" ..
                      "add_label_with_icon|big|`wProxy Menu       ````     |left|758|\n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ STATUS OTOMATISASI ]|left|9474|\n" ..
                      "add_textbox|`cGame Tax      : `e" .. currentTax .. "|\n" ..
                      "add_textbox|`cConvert Locks : " .. currentCvt .. "|\n" ..
                      "add_textbox|`cAuto Put Chand  : " .. currentWin .. "|\n" ..
                      "add_spacer|small|\n" ..
                      "text_scaling_string|SubsToIptxtxD|\n" ..
                      
                      -- TOMBOL UTAMA
                      "add_button_with_icon|btn_take|`wTake Bet|staticYellowFrame|6140|\n" ..
                      "add_button_with_icon|btn_tg|`wCek Gems|staticYellowFrame|112|\n" ..
                      "add_button_with_icon|btn_win|`wDrop Pos Win|staticYellowFrame|13810|\n" ..
                      "add_button_with_icon|btn_split|`wSplit Locks|staticYellowFrame|3560|\n" ..
                      "add_button_with_icon||END_LIST|noflags|0||\n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_button_with_icon|btn_putcan|`wPut Chand|staticYellowFrame|340|\n" ..
                      "add_button_with_icon|btn_cmd_show|`wCommand|staticYellowFrame|3524|\n" ..
                      "add_button_with_icon|orimen|`wSocial|staticYellowFrame|9474|\n" ..
                      "add_button_with_icon|btn_dbet|`wDrop Tax Profit|staticYellowFrame|1434|\n" ..
                      "add_button_with_icon||END_LIST|noflags|0||\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- KOORDINAT SETTING POSISI
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ Setting Posisi ]|left|32|\n" ..
                      "add_spacer|small|\n" ..
                      "add_button_with_icon|btn_set_box1|`wBox Kiri|staticYellowFrame|2836|\n" ..
                      "add_button_with_icon|btn_set_box2|`wBox Kanan|staticYellowFrame|2838|\n" ..
                      "add_button_with_icon|btn_set_win1|`wDrop Win Kiri|staticYellowFrame|13810|\n" ..
                      "add_button_with_icon|btn_set_win2|`wDrop Win Kanan|staticYellowFrame|13810|\n" ..
                      "add_button_with_icon||END_LIST|noflags|0||\n" ..
                      "add_button_with_icon|btn_set_sh1|`wGems Kiri|staticYellowFrame|112|\n" ..
                      "add_button_with_icon|btn_set_sh2|`wGems Kanan|staticYellowFrame|112|\n" ..
                      "add_button_with_icon|btn_set_sbet|`wSet Ubin Profit|staticYellowFrame|2840|\n" ..
                      "add_button_with_icon|btn_set_bk|`wSet Back Pos|staticYellowFrame|410|\n" ..
                      "add_button_with_icon||END_LIST|noflags|0||\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- TOMBOL UNTUK MEMBUKA MENU WARNA TERPISAH
                      "add_button|btn_open_color|`e[ Pengaturan Warna UI ]|noflags|0|\n" ..
                      "add_spacer|small|\n" ..
                      "end_dialog|proxy_menu|Cancel|Okay|\n"

    SendVariant({v1 = "OnDialogRequest", v2 = dialogStr})
end
-- =====================================================================
-- PERBAIKAN TEMA: PENYESUAIAN NAMA MENJADI HERGIPROXY & KODE WIKI GT
-- =====================================================================
local function openColorMenu()
    local chkRed    = (_G.ui_theme_current == "red") and 1 or 0
    local chkPurple = (_G.ui_theme_current == "purple") and 1 or 0
    local chkDefault= (_G.ui_theme_current == "default" or _G.ui_theme_current == nil) and 1 or 0
    local chkYellow = (_G.ui_theme_current == "yellow") and 1 or 0
    local chkGreen  = (_G.ui_theme_current == "green") and 1 or 0
    local chkBlack  = (_G.ui_theme_current == "black") and 1 or 0

    local dialogStr = "set_border_color|" .. (_G.ui_border_color or "112,86,191,255") .. "\n" ..
                      "set_bg_color|" .. (_G.ui_bg_color or "43,34,74,200") .. "\n" ..
                      "set_default_color|" .. (_G.ui_text_color or "`9") .. "\n" ..
                      "add_quick_exit|\n" ..
                      "add_label_with_icon|big|`w[#HergiProxy] UI Colors|left|9472|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 1: RED
                      "add_checkbox|chk_red|`4Red|" .. chkRed .. "|\n" ..
                      "add_textbox|`wWarm red interface theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 2: PURPLE
                      "add_checkbox|chk_purple|`5Purple|" .. chkPurple .. "|\n" ..
                      "add_textbox|`wClassic HergiProxy purple theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 3: DEFAULT+
                      "add_checkbox|chk_default|`3Default+|" .. chkDefault .. "|\n" ..
                      "add_textbox|`wDefault blue HergiProxy interface theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 4: YELLOW
                      "add_checkbox|chk_yellow|`9Yellow|" .. chkYellow .. "|\n" ..
                      "add_textbox|`wBright golden interface theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 5: GREEN
                      "add_checkbox|chk_green|`2Green|" .. chkGreen .. "|\n" ..
                      "add_textbox|`wFresh green interface theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- OPSI 6: BLACK
                      "add_checkbox|chk_black|`bBlack|" .. chkBlack .. "|\n" ..
                      "add_textbox|`wDark minimal interface theme.|\n" ..
                      "add_spacer|small|\n" ..
                      
                      -- TOMBOL NAVIGASI
                      "add_button|btn_apply_color|`wApply Color|noflags|0|\n" ..
                      "add_button|btn_close_color|`wClose|noflags|0|\n"

    SendVariant({v1 = "OnDialogRequest", v2 = dialogStr})
end
local function openCommandMenu()
    -- SINKRONISASI: Warna menu /cmd otomatis mendeteksi tema variabel global yang aktif
    
        local dialogStr = "set_border_color|" .. (_G.ui_border_color or "112,86,191,255") .. "\n" ..
                      "set_bg_color|" .. (_G.ui_bg_color or "43,34,74,200") .. "\n" ..
                      "set_default_color|" .. (_G.ui_text_color or "`9") .. "\n" ..
                      "add_quick_exit|\n" ..
                      "add_label_with_icon|big|`b[`9Hergi`cProxy`b] `9Feature|left|9474|\n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "Made by `cHergi |left|9472|\n" ..
                      "add_textbox|`9Discord: `8IREDST_|\n" ..
                      "add_spacer|small|\n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ SETTING ]|left|14514|\n" ..
                      "add_textbox|`c/panel `b[Buka Panel]|\n" ..
                      "add_textbox|`c/cmd `b[Buka Command]|\n" ..
                      "add_textbox|`c/split `b[Bagi 2 Lock]|\n" ..
                      "add_textbox|`c/cvt `b[Auto Convert Locks]|\n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ BJ BTK FEATURE ]|left|112|\n" ..
                      "add_textbox|`c/mode `b[Ganti Mode BJ atau BTK]|\n" ..
                      "add_textbox|`c/bk `b[Set Pos Sttandby]|\n" ..
                      "add_textbox|`c/box1 `b[Set Pos Box Bet Kiri]|\n" ..
                      "add_textbox|`c/box2 `b[Set Pos Box Bet Kanan]|\n" ..
                      "add_textbox|`c/poswin1 `b[Set Pos Drop Win Kiri]|\n" ..
                      "add_textbox|`c/poswin2 `b[Set Pos Drop Win Kanan]|\n" ..
                      "add_textbox|`c/sh1 `b[Set Pos Kiri]|\n" ..
                      "add_textbox|`c/sh2 `b[Set Pos gems kanan]|\n" ..         
                      "add_textbox|`c/tax `b[Ganti Tax]|\n" ..
                      "add_textbox|`c/take `b[Take Bet 1 & 2]|\n" ..
                      "add_textbox|`c/tg `b[Hitung & Cek Gems]|\n" ..
                      "add_textbox|`c/sbet `b[Set Ubin Profit Hasil Tax]|\n" ..
                      "add_textbox|`c/dbet `b[Drop Profit Hasil Tax ke Ubin Sbet]|\n" ..
                      "add_textbox|`c/win `b[Auto Drop Pos Win]|\n" ..
                      "add_textbox|`c/win1 `b[Drop Pos Win Kiri]|\n" ..
                      "add_textbox|`c/win2 `b[Drop Pos Win Kanan]|\n" ..
                      "add_textbox|`c/autoput `b[Auto Put Chand]| \n" ..
                      "add_spacer|small|\n" ..
                      
                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ SET POS CHAND MANUAL ]|left|18|\n" ..
                      "add_textbox|`c/kiri1 `b[Set Pos Chand Kiri 1]|\n" ..
                      "add_textbox|`c/kiri2 `b[Set Pos Chand Kiri 2]|\n" ..
                      "add_textbox|`c/kiri3 `b[Set Pos Chand Kiri 3]|\n" ..
                      "add_textbox|`c/kanan1 `b[Set Pos Chand Kanan 1]|\n" ..
                      "add_textbox|`c/kanan2 `b[Set Pos Chand Kanan 2]|\n" ..
                      "add_textbox|`c/kanan3 `b[Set Pos Chand Kanan 3]|\n" ..
                      "add_spacer|small|\n" ..

                      "add_label_with_icon|big|" .. (_G.ui_text_color or "`9") .. "[ DROP ]|left|13810|\n" ..
                      "add_textbox|`c/gd `b[Drop Total Win Manual]|\n" ..
                      "add_textbox|`c/daw `b[Drop All Lock]|\n" ..
                      "add_textbox|`c/cd `b[Custom Drop]|\n" ..
                      "add_textbox|`c/dwl `b[Drop World Lock]|\n" ..
                      "add_textbox|`c/ddl `b[Drop Diamond Lock]|\n" ..
                      "add_textbox|`c/dbgl `b[Drop Blue Gem Lock]|\n" ..
                      "add_textbox|`c/dtgl `b[Drop Tera Gem Lock]|\n" ..
                      "add_textbox|`c/dagl `b[Drop AGL - 100 BGL = 1 AGL]|\n" ..
                      "add_textbox|`c/game `b[Contoh: /game 1AGL 50BGL 20DL 5WL]|\n" ..
                      "add_spacer|small|\n" ..
                      "add_quick_exit|\n" ..
                      "end_dialog|command_menu|Kembali|Selesai|\n"

    SendVariant({v1 = "OnDialogRequest", v2 = dialogStr})
end

showOverlay("`9Ketik `c/panel `9Show All Menu ")

AddHook(function(packet)
    if packet.type == 3 and waitingChandPos then
        local px = packet.px
        local py = packet.py
        
        if not px or px == 0 then px = math.floor((packet.x or 0) / 32) end
        if not py or py == 0 then py = math.floor((packet.y or 1) / 32) end
        
        local targetKey = waitingChandPos.key
        local label = waitingChandPos.label
        
        if targetKey == "sh1" then
            -- Menerapkan set instan 3 tile ke kiri secara horizontal dari titik punch
            tile.pos1 = { {x = px, y = py}, {x = px - 1, y = py}, {x = px - 2, y = py} }
            pos.kiri = tile.pos1
            SendPacket(2, "action|input\n|text|`9Pos Gems 1 `2Done")
        elseif targetKey == "sh2" then
            -- Menerapkan set instan 3 tile ke kanan secara horizontal dari titik punch
            tile.pos2 = { {x = px, y = py}, {x = px + 1, y = py}, {x = px + 2, y = py} }
            pos.kanan = tile.pos2
            SendPacket(2, "action|input\n|text|`9Pos Gems 2 `2Done")
        elseif targetKey == "sbet" then
            -- Menyimpan ubin khusus profit tax owner
            pos.sbet = {x = px, y = py}
        elseif waitingChandPos.index then
            local targetIdx = tonumber(waitingChandPos.index)
            if not pos[targetKey] then pos[targetKey] = {} end
            pos[targetKey][targetIdx] = {x = px, y = py}
        else
            pos[targetKey] = {x = px, y = py}
        end
        
        if targetKey == "box1" or targetKey == "box2" or targetKey == "win1"
            or targetKey == "win2" or targetKey == "sbet" then
            greenBox(px, py)
        end
        showOverlay("`9Pos `2" .. label .. " `9DONE!")
        waitingChandPos = nil
        return true
    end
end, "OnSendPacketRaw")

AddHook(function(varlist)
end, "OnVariant")
    -- =====================================================================
    -- MEMBUKA PROXY MENU VIA TOMBOL SOCIAL ASLI GAME (BUKAN MAILBOX)
    -- =====================================================================
local function proxyHandler(p_type, s)
    if s:find("action|friends\n") then
        openProxyMenu()
        return true 
    end
    -- =====================================================================
    -- GANTI HANYA BAGIAN DETEKSI TOMBOL PANEL DI BAWAH INI
    -- =====================================================================
    if s:find("buttonClicked|btn_take") then
        local betL = checkBet(pos.box1)
        local betR = checkBet(pos.box2)
        if betL == 0 and betR == 0 then
            showOverlay("`4[HERGI] NO BET!")
        elseif betL ~= betR then 
            showOverlay("`4[ BET NOT EQUAL ]\n`w" .. formatLocks(betL) .. " vs " .. formatLocks(betR))
        else
            local totalScan = betL + betR
            runThread(function() runSequentialTake(totalScan, betL, betR) end)
        end
        return true
    end

    if s:find("buttonClicked|btn_tg") then
        takeGems() 
        return true
    end

    if s:find("buttonClicked|btn_dbet") then
        executeDropProfitBet()
        return true
    end

    if s:find("buttonClicked|btn_set_sbet") then
        waitingChandPos = {key = "sbet", index = nil, label = "UBIN PROFIT SBET"}
        showOverlay("`9Silakan PUNCH tile untuk UBIN PROFIT TAX")
        return true
    end

    -- =====================================================================
    -- LOGIKA UI BUTTON: Drop Pemenang (btn_win)
    -- =====================================================================
    if s:find("buttonClicked|btn_win") then
        local winner = (gameMode == "BJ") and determineWinnerBJ(cg1, cg2) or (cg1 > cg2 and "LEFT" or (cg1 < cg2 and "RIGHT" or "TIE"))
        if winner == "LEFT" then
            if pos.win1 and pos.win1.x then 
                runThread(function() executeDrop(pos.win1, "LEFT") end)
            else showOverlay("`4Pos Drop Win 1 Kosong!") end 
        elseif winner == "RIGHT" then  
            if pos.win2 and pos.win2.x then 
                runThread(function() executeDrop(pos.win2, "RIGHT") end)
            else showOverlay("`4Pos Drop Win 2 Kosong!") end
        else
            showOverlay("`4Hasil Game TIE / Belum Cek Gems!")
        end
        return true
    end

    -- =====================================================================
    -- PERINTAH CHAT MANUAL: /win1, /win2, /win (ANTI-GAGAL SENSITIVE)
    -- =====================================================================
    if s:find("/win1", 1, true) or s:find("text|/win1") then
        if pos.win1 and pos.win1.x and pos.win1.y then 
            greenBoxPos(pos.win1)
            runThread(function() executeDrop(pos.win1, "LEFT") end)
        else showOverlay("`4Pos Drop Win 1 Kosong!") end
        return true
    end

    if s:find("/win2", 1, true) or s:find("text|/win2") then
        if pos.win2 and pos.win2.x and pos.win2.y then 
            greenBoxPos(pos.win2)
            runThread(function() executeDrop(pos.win2, "RIGHT") end)
        else showOverlay("`4Pos Drop Win 2 Kosong!") end
        return true
    end

    if s:find("/win", 1, true) or s:find("text|/win") then
        local winner = (gameMode == "BJ") and determineWinnerBJ(cg1, cg2) or (cg1 > cg2 and "LEFT" or (cg1 < cg2 and "RIGHT" or "TIE"))
        if winner == "LEFT" then
            if pos.win1 and pos.win1.x and pos.win1.y then 
                greenBoxPos(pos.win1)
                runThread(function() executeDrop(pos.win1, "LEFT") end)
            else showOverlay("`4Pos Drop Win 1 Kosong!") end 
        elseif winner == "RIGHT" then  
            if pos.win2 and pos.win2.x and pos.win2.y then 
                greenBoxPos(pos.win2)
                runThread(function() executeDrop(pos.win2, "RIGHT") end)
            else showOverlay("`4Pos Drop Win 2 Kosong!") end
        else
            showOverlay("`4Hasil Game TIE / Belum /tg!")
        end
        return true
    end

    if s:find("buttonClicked|btn_split") then
        runInventorySplit() 
        return true
    end

    -- TAMBAHKAN DETEKSI TOMBOL SOCIAL DI SINI
    if s:find("buttonClicked|orimen") then
        SendPacket(2, "action|friends\ndelay|0")
        return true
    end
        -- =====================================================================
    -- TAMBAHKAN LOGIKA KLIK TOMBOL SEtPOS BARU DI AddHook ("OnSendPacket")
    -- =====================================================================
    if s:find("buttonClicked|btn_set_box1") then
        waitingChandPos = {key = "box1", index = nil, label = "BOX BET KIRI"}
        showOverlay("`9Silakan PUNCH tile untuk BOX BET KIRI")
        return true
    end

    if s:find("buttonClicked|btn_set_box2") then
        waitingChandPos = {key = "box2", index = nil, label = "BOX BET KANAN"}
        showOverlay("`9Silakan PUNCH tile untuk BOX BET KANAN")
        return true
    end

    if s:find("buttonClicked|btn_set_win1") then
        waitingChandPos = {key = "win1", index = nil, label = "DROP WIN KIRI"}
        showOverlay("`9Silakan PUNCH tile untuk DROP WIN KIRI")
        return true
    end

    if s:find("buttonClicked|btn_putcan") then
        runThread(executeGemsPutChandSequence)
        return true
    end

    if s:find("buttonClicked|btn_set_win2") then
        waitingChandPos = {key = "win2", index = nil, label = "DROP WIN KANAN"}
        showOverlay("`9Silakan PUNCH tile untuk DROP WIN KANAN")
        return true
    end

    -- =====================================================================
    -- PERBAIKAN LOGIKA APPLY WARNA DISESUAIKAN DENGAN KODE WIKI GT CHAT
    -- =====================================================================
    if s:find("buttonClicked|btn_apply_color") then
        if s:find("chk_red|1") then
            _G.ui_theme_current = "red"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "255,39,29,255", "60,10,20,210", "`4"
            showOverlay("`4[HergiProxy] UI Switched to Crazy Red!")
        elseif s:find("chk_purple|1") then
            _G.ui_theme_current = "purple"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "235,183,255,255", "43,34,74,200", "`5"
            showOverlay("`5[HergiProxy] UI Switched to Pinky Purple!")
        elseif s:find("chk_default|1") then
            _G.ui_theme_current = "default"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "191,218,255,255", "10,25,50,210", "`3"
            showOverlay("`3[HergiProxy] UI Switched to Light Blue!")
        elseif s:find("chk_yellow|1") then
            _G.ui_theme_current = "yellow"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "255,238,125,255", "40,30,10,210", "`9"
            showOverlay("`9[HergiProxy] UI Switched to Yellow!")
        elseif s:find("chk_green|1") then
            _G.ui_theme_current = "green"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "73,252,0,255", "15,45,25,210", "`2"
            showOverlay("`2[HergiProxy] UI Switched to Green!")
        elseif s:find("chk_black|1") then
            _G.ui_theme_current = "black"
            _G.ui_border_color, _G.ui_bg_color, _G.ui_text_color = "50,50,50,255", "0,0,0,235", "`b"
            showOverlay("`b[HergiProxy] UI Switched to Black!")
        end
        -- Buka kembali menu warna agar visual centang dan background langsung segar teraplikasi
        openColorMenu()
        return true
    end

    -- TOMBOL CLOSE: KEMBALI KE PANEL UTAMA
    if s:find("buttonClicked|btn_close_color") or s:find("dialog_name|color_menu") and s:find("buttonClicked|end_dialog") then
        openProxyMenu()
        return true
    end

    -- MENANGKAP PERINTAH CHAT MANUAL /COLOR ATAU TOMBOL DI PANEL UTAMA
    if s:find("buttonClicked|btn_open_color") or s:find("/color") then
        openColorMenu()
        return true
    end
    -- =====================================================================
    -- LOGIKA KLIK TOMBOL BARU (/SH1, /SH2, DAN WARNA)
    -- =====================================================================
    if s:find("buttonClicked|btn_set_sh1") then
        waitingChandPos = {key = "sh1", index = nil, label = "GEMS KIRI"} 
        showOverlay("`9Silakan `cPUNCH `9atau `cPUT CHAND `ountuk GEMS KIRI") 
        return true
    end

    if s:find("buttonClicked|btn_set_sh2") then
        waitingChandPos = {key = "sh2", index = nil, label = "GEMS KANAN"} 
        showOverlay("`9Silakan `cPUNCH `9atau `cPUT CHAND `9untuk GEMS KANAN") 
        return true
    end

    if s:find("buttonClicked|btn_set_bk") then
        setPosHere("back", "STANDBY (BACK)")
        return true
    end
    -- ====================================================================
    if s:find("buttonClicked|btn_cmd_show") then
        openCommandMenu()
        return true
    end

    if s:find("dialog_name|command_menu") then
        if s:find("buttonClicked|end_dialog") then
            openProxyMenu()
        end
        return true
    end
    -- =====================================================================
    
        -- [3] DATA LOGIKA PERINTAH CHAT MANUAL ASLI (URUTAN TIDAK BERUBAH)
    if s:find("action|menu", 1, true) or s:find("/panel", 1, true) or s == "/panel" then
        openProxyMenu()
        return true
    end
    -- =====================================================================
    -- PERBAIKAN: /PUT & /PUT1 DIHAPUS, /PUT2 DIGANTI MENJADI /AUTOPUT (SILENT)
    -- =====================================================================
    if s:find("/autoput") then 
        autoPutWin = not autoPutWin 
        local stateText = autoPutWin and "`2ACTIVE" or "`4OFF"
        showOverlay("`9Auto Put Chand: " .. stateText)
        return true 
    end

    if s:find("/sbet", 1, true) then 
        greenBoxPos(pos.sbet)
        waitingChandPos = {key = "sbet", index = nil, label = "UBIN PROFIT SBET"} 
        showOverlay("`9Silakan PUNCH tile untuk UBIN PROFIT TAX") 
        return true 
    end
    
    if s:find("/dbet", 1, true) then 
        executeDropProfitBet() 
        return true 
    end

    -- =====================================================================
    -- PERINTAH CHAT: /GEMS (OTOMATIS PUT CHAND KELILING DI SH1 & SH2)
    -- =====================================================================
    if s:find("/gems", 1, true) or s == "/gems" then
        runThread(executeGemsPutChandSequence)
        return true
    end

    -- FIXED PATTERN: Menerima angka desimal (titik/koma) seperti 1.5 atau 2.5
    if s:find("^action|input\n|text|/tax") or s:find("/tax") then
        local taxVal = s:match("/tax%s+([%d%.%,]+)")
        if taxVal then
            taxVal = taxVal:gsub(",", ".") -- Konversi koma ke titik agar dibaca Lua sebagai float
            local_tax = tonumber(taxVal)
            showOverlay("`9Tax berhasil diubah ke: `2" .. local_tax .. "%")
        else
            showOverlay("`9[HERGI] `4Format salah! Gunakan: /tax <angka>")
        end
        return true
    end
    -- =====================================================================
    -- PERINTAH CHAT: /game (MURNI 3 MATU UANG: WL, DL, BGL)
    -- =====================================================================
    if s:find("^action|input\n|text|/game") or s:find("/game") then
        local gameArgs = s:match("/game%s+(.*)")
        if gameArgs and gameArgs ~= "" then
            gameArgs = gameArgs:upper()
            
            local totalWlPerSide = 0
            local hasValidUnit = false
            
            -- Membaca argumen koin yang diinput di chat
            for amount, unit in gameArgs:gmatch("(%d+)%s*(%a+)") do
                local amtNum = tonumber(amount) or 0
                if unit == "AGL" then
                    totalWlPerSide = totalWlPerSide + (amtNum * 1000000)
                    hasValidUnit = true
                elseif unit == "BGL" then 
                    totalWlPerSide = totalWlPerSide + (amtNum * 10000)
                    hasValidUnit = true
                elseif unit == "DL" then
                    totalWlPerSide = totalWlPerSide + (amtNum * 100)
                    hasValidUnit = true
                elseif unit == "WL" then
                    totalWlPerSide = totalWlPerSide + amtNum
                    hasValidUnit = true
                end
            end

            -- Validasi jika salah ketik atau salah memasukkan nama koin
            if not hasValidUnit or totalWlPerSide == 0 then
                showOverlay("`4[HERGI] Format salah! Gunakan WL/DL/BGL/AGL")
                return true
            end

            -- Rumus perhitungan total taruhan 2 box & potongan pajak
            local totalBetScan = totalWlPerSide * 2
            local local_jatuh = totalBetScan - math.floor(totalBetScan * local_tax / 100)
            local total_pajak = totalBetScan - local_jatuh
            
            _G.pajak_game_terakhir = total_pajak
            _G.jatuh_game_terakhir = local_jatuh
            amt = totalBetScan
            jatuh = local_jatuh

            local strSideBet = formatLocks(totalWlPerSide)
            local strWin = formatLocks(local_jatuh)
            local strPajak = formatLocks(total_pajak)
            
            -- OVERLAY SAAT /GAME DIKETIK (TANPA HEADBUBBLE)
            local strOverlay = "`wBoth Bets Equal\n" ..
                               "`wpos1: `#" .. strSideBet .. "\n" ..
                               "`wpos2: `#" .. strSideBet .. "\n" ..
                               "`w" .. local_tax .. "% Tax\n" ..
                               "`wTotal Tax: `4" .. strPajak .. "\n" ..
                               "`wAmount To Drop: `q" .. strWin
            showOverlay(strOverlay)
        else
            showOverlay("`4Format salah! Contoh: /game 20BGL 50DL atau /game 1AGL")
        end
        return true
    end
    -- =====================================================================
    -- Mencegah bug looping respons dialog kosong
    if s:find("dialog_name|proxy_menu") then
        return true
    end

    if s:find("/nigga", 1, true) then SendPacket(2, "action|setSkin\ncolor|999,") showOverlay("`wIM THE \" `b> N <`w \" WORDS") return true end

    if s:find("/mode", 1, true) then
        if gameMode == "BJ" then gameMode = "BTK" else gameMode = "BJ" end
        showOverlay("`9Mode Switched to: `2" .. gameMode)
        pubChat("`0MODE : `b" .. gameMode) -- Mengirim chat bersih ke world: MODE : BJ / BTK
        return true
    end

    if s:find("/box1", 1, true) then greenBoxPos(pos.box1) waitingChandPos = {key = "box1", index = nil, label = "BOX BET KIRI"} showOverlay("`9Silakan PUNCH tile untuk BOX BET KIRI") return true end
    if s:find("/box2", 1, true) then greenBoxPos(pos.box2) waitingChandPos = {key = "box2", index = nil, label = "BOX BET KANAN"} showOverlay("`9Silakan PUNCH tile untuk BOX BET KANAN") return true end
    if s:find("/poswin1", 1, true) then greenBoxPos(pos.win1) waitingChandPos = {key = "win1", index = nil, label = "DROP WIN KIRI"} showOverlay("`9Silakan PUNCH tile untuk DROP WIN KIRI") return true end
    if s:find("/poswin2", 1, true) then greenBoxPos(pos.win2) waitingChandPos = {key = "win2", index = nil, label = "DROP WIN KANAN"} showOverlay("`9Silakan PUNCH tile untuk DROP WIN KANAN") return true end
    if s:find("/bk", 1, true) or s == "/bk" then 
        setPosHere("back", "STANDBY (BACK)") 
        return true 
    end
        
    if s:find("/sh1", 1, true) then 
        waitingChandPos = {key = "sh1", index = nil, label = "GEMS KIRI"} 
        showOverlay("9Silakan `cPUNCH `9atau `cPUT CHAND `9untuk GEMS KIRI") 
        return true 
    end
    if s:find("/sh2", 1, true) then 
        waitingChandPos = {key = "sh2", index = nil, label = "GEMS KANAN"} 
        showOverlay("9Silakan `cPUNCH `9atau `cPUT CHAND `9untuk GEMS KANAN") 
        return true 
    end
    
    if s:find("/kiri1", 1, true) then waitingChandPos = {key = "kiri", index = 1, label = "CHAND KIRI 1"} showOverlay("`9Silakan PUNCH tile untuk KIRI 1") return true end
    if s:find("/kiri2", 1, true) then waitingChandPos = {key = "kiri", index = 2, label = "CHAND KIRI 2"} showOverlay("`9Silakan PUNCH tile untuk KIRI 2") return true end 
    if s:find("/kiri3", 1, true) then waitingChandPos = {key = "kiri", index = 3, label = "CHAND KIRI 3"} showOverlay("`9Silakan PUNCH tile untuk KIRI 3") return true end
    if s:find("/kanan1", 1, true) then waitingChandPos = {key = "kanan", index = 1, label = "CHAND KANAN 1"} showOverlay("`9Silakan PUNCH tile untuk KANAN 1") return true end 
    if s:find("/kanan2", 1, true) then waitingChandPos = {key = "kanan", index = 2, label = "CHAND KANAN 2"} showOverlay("`9Silakan PUNCH tile untuk KANAN 2") return true end
    if s:find("/kanan3", 1, true) then waitingChandPos = {key = "kanan", index = 3, label = "CHAND KANAN 3"} showOverlay("`9Silakan PUNCH tile untuk KANAN 3") return true end

    if s:find("/tg", 1, true) then takeGems() return true end
    if s:find("/take", 1, true) then
        greenBoxPos(pos.box1)
        Sleep(50)
        greenBoxPos(pos.box2)
        local betL = checkBet(pos.box1)
        local betR = checkBet(pos.box2)
        if betL == 0 and betR == 0 then
            showOverlay("`4[HERGI] NO BET!")
        elseif betL ~= betR then 
            showOverlay("`4[ BET NOT EQUAL ]\n`w" .. formatLocks(betL) .. " vs " .. formatLocks(betR))
        else
            local totalScan = betL + betR
            runThread(function() runSequentialTake(totalScan, betL, betR) end)
        end
        return true
    end

    if s:find("/cvt", 1, true) or s == "/cvt" then
        autoConvert = not autoConvert
        local stateText = autoConvert and "`2ACTIVE" or "`4OFF"
        showOverlay("`9Auto Convert: " .. stateText)
        return true
    end

    if s:find("/split", 1, true) or s == "/split" then
        runInventorySplit()
        return true
    end
    -- =====================================================================
    -- PERINTAH CHAT: /vgems (ON/OFF VISUAL NUMBER GEMS)
    -- =====================================================================
    if s:find("/vgems", 1, true) or s == "/vgems" then
        featureState.cgemsEnabled = not featureState.cgemsEnabled
        local stateText = featureState.cgemsEnabled and "`2ACTIVE" or "`4OFF"
        showOverlay("`9Visual Number Gems: " .. stateText)
        return true
    end
    
    if s:find("/cek") then
        local ok, objects = pcall(GetObjectList)
        if ok and type(objects) == "table" then
            local totals = {}
            for _, obj in pairs(objects) do
                if obj and obj.itemid == 112 then
                    local ox = obj.posX or (obj.pos and obj.pos.x)
                    local oy = obj.posY or (obj.pos and obj.pos.y)
                    if ox and oy then
                        local tx = math.floor(tonumber(ox) / 32)
                        local ty = math.floor(tonumber(oy) / 32)
                        local key = tx .. ":" .. ty
                        totals[key] = (totals[key] or 0) + (tonumber(obj.amount) or 0)
                    end
                end
            end
            
            local countTile = 0
            for key, total in pairs(totals) do
                if total > 0 then
                    local tx, ty = key:match("([^:]+):([^:]+)")
                    tx, ty = tonumber(tx), tonumber(ty)
                    if tx and ty then
                        local drop_x = tx * 32
                        local drop_y = ty * 32
                        
                        if gemState then gemState.lastTotal[key] = total end
                        
                        -- SISTEM KEDIP ESTAFET 3X (BEGITU MAU HILANG LANGSUNG RE-SPAWN)
                        runThread(function()
                            for i = 1, 3 do
                                SendPacketRaw(true, {
                                    ["type"] = 17, 
                                    netid = 0, 
                                    secnetid = 0, 
                                    state = 0, 
                                    value = 0,
                                    x = drop_x + 16, 
                                    y = drop_y + 12,
                                    xspeed = 1, 
                                    yspeed = 181, 
                                    px = 0, 
                                    py = 0,
                                    time = total
                                })
                                -- Jeda tunggu 1100ms (1.1 detik) agar pas angka mau hilang, loop berikutnya langsung memunculkan lagi
                                Sleep(600) 
                            end
                        end)
                        countTile = countTile + 1
                    end
                end
            end
            -- Overlay sukses sudah dihapus sesuai permintaan
        else
            showOverlay("`9[HERGI] `4Gagal memindai objek dunia!")
        end
        return true
    end

    if s:find("/cd", 1, true) then
        local totalWlInput = s:match("/cd%s+(%d+)")
        if totalWlInput then
            local totalWls = tonumber(totalWlInput)
            runThread(function()
                showOverlay("`9Processing Custom Drop...")
                local c_agl, c_bgl, c_dl, c_wl = splitLocks(totalWls)

                balanceLocks(c_agl, c_bgl, c_dl, c_wl)
                Sleep(200)

                local strCustom = formatLocks(totalWls)
                pubChat("`9[HERGI] `0DROP `c" .. strCustom .. "")

                local drops = { {id = 8470, count = c_agl}, {id = 7188, count = c_bgl}, {id = 1796, count = c_dl}, {id = 242, count = c_wl} }
                for _, d in ipairs(drops) do if d.count > 0 then dropItemGL(d.id, d.count) Sleep(350) end end
                showOverlay("`2Custom Drop DONE!")
            end)
        end
        return true
    end
    if s:find("/dwl", 1, true) then
        local amount, loop = s:match("/dwl%s+(%d+)x(%d+)")
        if not amount then amount = s:match("/dwl%s+(%d+)") loop = 1 end
        if amount then
            runThread(function()
                local totalWlNeeded = tonumber(amount) * tonumber(loop)
                local tasBgl = getItem(7188) 
                local tasDl  = getItem(1796)
                local tasWl  = getItem(242)
                local totalTasWl = (getItem(8470) * 1000000) + (tasBgl * 10000) + (tasDl * 100) + tasWl

                if totalTasWl < totalWlNeeded then showOverlay("`4Gagal! Stok WL tidak cukup.") return true end

                local c_agl = 0
                local c_bgl = 0
                local c_dl  = math.floor(totalWlNeeded / 100)
                local c_wl  = totalWlNeeded % 100

                balanceLocks(c_agl, c_bgl, c_dl, c_wl)
                Sleep(250)

                local drops = { {id = 1796, count = c_dl}, {id = 242, count = c_wl} }
                for _, d in ipairs(drops) do if d.count > 0 then dropItemGL(d.id, d.count) Sleep(350) end end
                showOverlay("`2Drop WL DONE!")
            end)
        end
        return true
    end

    if s:find("/ddl", 1, true) then
        local amount, loop = s:match("/ddl%s+(%d+)x(%d+)")
        if not amount then amount = s:match("/ddl%s+(%d+)") loop = 1 end
        if amount then
            runThread(function()
                local totalDlInput = tonumber(amount) * tonumber(loop)
                local tasBgl = getItem(7188) 
                local tasDl  = getItem(1796)
                local tasWl  = getItem(242)
                local totalTasDl = (getItem(8470) * 10000) + (tasBgl * 100) + tasDl + math.floor(tasWl / 100)

                if totalTasDl < totalDlInput then showOverlay("`4Gagal! Stok DL tidak cukup.") return true end

                local c_bgl = math.floor(totalDlInput / 100)
                local c_dl  = totalDlInput % 100

                balanceLocks(c_bgl, c_dl, 0)
                Sleep(250)

                local drops = { {id = 7188, count = c_bgl}, {id = 1796, count = c_dl} }
                for _, d in ipairs(drops) do if d.count > 0 then dropItemGL(d.id, d.count) Sleep(350) end end
                showOverlay("`2Drop DL DONE!")
            end)
        end
        return true
    end

    if s:find("/dbgl", 1, true) then 
        local amount, loop = s:match("/dbgl%s+(%d+)x(%d+)")
        if not amount then amount = s:match("/dbgl%s+(%d+)") loop = 1 end
        if amount then
            runThread(function()
                local totalBglNeeded = tonumber(amount) * tonumber(loop)
                local tasBgl = getItem(7188) 
                local tasDl  = getItem(1796)
                local totalTasBgl = (getItem(8470) * 100) + tasBgl + math.floor(tasDl / 100)

                if totalTasBgl < totalBglNeeded then showOverlay("`4Gagal! Stok BGL tidak cukup.") return true end
                
                balanceLocks(totalBglNeeded, 0, 0)
                Sleep(250)
                
                if totalBglNeeded > 0 then
                    dropItemGL(7188, totalBglNeeded)
                    Sleep(350)
                end
                showOverlay("`2Drop BGL DONE!")
            end)
        end
        return true
    end
    -- =====================================================================
    -- PERINTAH /DTGL - UTUH DENGAN AUTO BALANCING DUA ARAH
    -- =====================================================================
    if s:find("/dtgl", 1, true) then 
        local amount, loop = s:match("/dtgl%s+(%d+)x(%d+)")
        if not amount then amount = s:match("/dtgl%s+(%d+)") loop = 1 end
        if amount then
            runThread(function()
                local totalTglNeeded = tonumber(amount) * tonumber(loop)
                
                local tasTgl = getItem(8470)
                local tasBgl = getItem(7188)
                local totalTasTgl = tasTgl + math.floor(tasBgl / 100)

                if totalTasTgl < totalTglNeeded then 
                    showOverlay("`4Gagal! Total TGL di tas tidak cukup.")
                    return true 
                end
                
                -- Jalankan balancing untuk memicu auto-combine /cv2 jika TGL fisik kurang tapi BGL melimpah
                balanceLocks(totalTglNeeded, 0, 0, 0)
                Sleep(250)
                
                local sisaDrop = totalTglNeeded
                while sisaDrop > 0 do
                    local dropNow = math.min(sisaDrop, 200)
                    dropItemGL(8470, dropNow) 
                    Sleep(120) 
                    sisaDrop = sisaDrop - dropNow
                end

                local strTotalDrop = formatLocks(totalTglNeeded * 1000000)
                LogToConsole("`9[HERGI] Sukses Drop TGL: " .. strTotalDrop)
            end)
        end
        return true
    end
    
    -- PERINTAH /DAGL BARU - AGL 8470, 100 BGL = 1 AGL
    if s:find("/dagl", 1, true) then
        local amount, loop = s:match("/dagl%s+(%d+)x(%d+)")
        if not amount then amount = s:match("/dagl%s+(%d+)") loop = 1 end
        if amount then
            runThread(function()
                local totalAglNeeded = tonumber(amount) * tonumber(loop)
                local tasAgl = getItem(8470)
                local tasBgl = getItem(7188)
                local totalTasAgl = tasAgl + math.floor(tasBgl / 100)
                if totalTasAgl < totalAglNeeded then showOverlay("`4Gagal! Total AGL di tas tidak cukup. Punya: " .. totalTasAgl .. " AGL") return true end
                balanceLocks(totalAglNeeded, 0, 0, 0)
                Sleep(250)
                local sisaDrop = totalAglNeeded
                while sisaDrop > 0 do
                    local dropNow = math.min(sisaDrop, 200)
                    dropItemGL(8470, dropNow)
                    Sleep(120)
                    sisaDrop = sisaDrop - dropNow
                end
                LogToConsole("`9[HERGI] Sukses Drop AGL: " .. formatLocks(totalAglNeeded * 1000000))
                showOverlay("`2Drop AGL DONE: " .. totalAglNeeded .. " AGL")
            end)
        end
        return true
    end
    if s:find("/gd", 1, true) or s == "/gd" then
        local nominalJatuh = jatuh
        if (not nominalJatuh or nominalJatuh <= 0) and _G.jatuh_game_terakhir and _G.jatuh_game_terakhir > 0 then
            nominalJatuh = _G.jatuh_game_terakhir
        end

        if not nominalJatuh or nominalJatuh <= 0 then 
            headBubble("`4Nominal Game Kosong!")
            return true 
        end 

        -- Eksekusi /gd instan tanpa memunculkan teks overlay di layar
        runThread(function()
            local totalWls = nominalJatuh
            local c_agl, c_bgl, c_dl, c_wl = splitLocks(totalWls)
            
            balanceLocks(c_agl, c_bgl, c_dl, c_wl)
            Sleep(80) 
            
            headBubble("`9[HERGI] `0DROP `c" .. formatLocks(totalWls))
            
            local drops = { {id = 8470, count = c_agl}, {id = 7188, count = c_bgl}, {id = 1796, count = c_dl}, {id = 242, count = c_wl} }
            for _, d in ipairs(drops) do 
                if d.count > 0 then 
                    dropItemGL(d.id, d.count) 
                    Sleep(70) 
                end 
            end
        end)
        return true
    end

    if s:find("/daw", 1, true) or s == "/daw" then
        runThread(function()
            local invAgl, invBgl, invDl, invWl = getItem(8470), getItem(7188), getItem(1796), getItem(242)
            if invAgl == 0 and invBgl == 0 and invDl == 0 and invWl == 0 then showOverlay("`4Inventory Kosong!") return true end

            showOverlay("`9Dropping ALL locks...")
            local drops = { {id = 8470, count = invAgl}, {id = 7188, count = invBgl}, {id = 1796, count = invDl}, {id = 242, count = invWl} }
            for _, d in ipairs(drops) do if d.count > 0 then dropItemGL(d.id, d.count) Sleep(350) end end
            showOverlay("`2Drop All DONE!")
        end)
        return true
    end
    
    return false
end
AddHook(proxyHandler, "OnSendPacket")
-- =====================================================================
-- BAGIAN PALING BAWAH SKRIP: SISTEM UTAMA LOOP & AUTOMATIC RENDER GEMS
-- =====================================================================

-- Variabel memori untuk mencatat jumlah gems terakhir di setiap ubin
if not gemState then
    gemState = { lastTotal = {}, lastCollectedGems = nil }
end

local function scanDanRenderGemsOtomatis()
    local ok, objects = pcall(GetObjectList)
    if not ok or type(objects) ~= "table" then return end

    local totals = {}

    for _, obj in pairs(objects) do
        if obj and obj.itemid == 112 then
            local ox = obj.posX or (obj.pos and obj.pos.x)
            local oy = obj.posY or (obj.pos and obj.pos.y)
            if ox and oy then
                local tx = math.floor(tonumber(ox) / 32)
                local ty = math.floor(tonumber(oy) / 32)
                local key = tx .. ":" .. ty
                local amount = tonumber(obj.amount) or 0

                if amount > 0 then
                    totals[key] = (totals[key] or 0) + amount
                end
            end
        end
    end

    for key, total in pairs(totals) do
        if total > 0 and (not gemState.lastTotal[key] or gemState.lastTotal[key] < total) then
            gemState.lastTotal[key] = total
            
            local tx, ty = key:match("([^:]+):([^:]+)")
            tx, ty = tonumber(tx), tonumber(ty)
            
            if tx and ty then
                local drop_x = tx * 32
                local drop_y = ty * 32
                
                -- SISTEM TEMBAK VISUAL 1X (TANPA KEDIP / LOOP)
                runThread(function()
                    SendPacketRaw(true, {
                        ["type"] = 17,
                        netid = 0,
                        secnetid = 0,
                        state = 0,
                        value = 0,
                        x = drop_x + 16, 
                        y = drop_y + 12,
                        xspeed = 1,
                        yspeed = 181,
                        px = 0,
                        py = 0,
                        time = total
                    })
                end)
                end
        elseif total > 0 and gemState.lastTotal[key] > total then
            gemState.lastTotal[key] = total
        end
    end

    for key in pairs(gemState.lastTotal) do
        if not totals[key] then
            gemState.lastTotal[key] = nil
        end
    end
end

-- MAINLOOP VERSI TERBARU: Berjalan super cepat mendeteksi gems yang muncul di lantai
local function mainLoop()
    while true do
        Sleep(30) -- Jeda cepat 30ms agar visual angka muncul instan pas gems keluar
        
        -- Pemicu otomatisasi visual gems saat muncul
        if featureState and featureState.cgemsEnabled then
            scanDanRenderGemsOtomatis()
        elseif featureState == nil then
            -- Jaga-jaga jika variabel belum terdefinisi di part 1
            scanDanRenderGemsOtomatis()
        end
        
        if autoConvert and not dropM then
            if getItem(242) >= 100 or getItem(1796) >= 100 then
                processConvertWithDelay()
                Sleep(500) 
            end
        end
    end
end

-- Jalankan loop utama permainan
runThread(mainLoop)
-- ==========================================
-- EY'S MODULE - SHORTCUT COMMAND
-- ==========================================
local eyCmds = {
    EY_Win     = "action|input\n|text|/win",
    EY_Win1    = "action|input\n|text|/win1",
    EY_Win2    = "action|input\n|text|/win2",
    EY_Take    = "action|input\n|text|/take",
    EY_Tg      = "action|input\n|text|/tg",
    EY_Cek     = "action|input\n|text|/cek",
    EY_Split   = "action|input\n|text|/split",
    EY_Dbet    = "action|input\n|text|/dbet",
    EY_AutoPut = "action|input\n|text|/autoput",
    EY_PutCan  = "action|dialog_return\ndialog_name|proxy_menu\nbuttonClicked|btn_putcan",
}

local eyJson = [[
{
  "sub_name": "Ey's Module", "icon": "Verified", "description": "Shortcut command Hergi",
  "menu": [
    {"type":"tooltip","icon":"Verified","text":"SHORTCUT COMMAND","support_text":"Tekan toggle untuk jalanin command","background":"true"},
    {"type":"toggle_button","text":"/win","alias":"EY_Win","default":false},
    {"type":"toggle_button","text":"/win1","alias":"EY_Win1","default":false},
    {"type":"toggle_button","text":"/win2","alias":"EY_Win2","default":false},
    {"type":"toggle_button","text":"/take","alias":"EY_Take","default":false},
    {"type":"toggle_button","text":"/tg","alias":"EY_Tg","default":false},
    {"type":"toggle_button","text":"/cek","alias":"EY_Cek","default":false},
    {"type":"toggle_button","text":"/split","alias":"EY_Split","default":false},
    {"type":"toggle_button","text":"/dbet","alias":"EY_Dbet","default":false},
    {"type":"toggle_button","text":"/autoput","alias":"EY_AutoPut","default":false},
    {"type":"toggle_button","text":"/putcan","alias":"EY_PutCan","default":false}
  ]
}
]]
addIntoModule(eyJson)

-- Abaikan event saat script baru load (Growlauncher memanggil onValue untuk nilai awal/tersimpan)
local eyReady = false
runThread(function()
    Sleep(3000)
    eyReady = true
end)

AddHook(function(_, alias, val)
    local packet = eyCmds[alias]
    if not packet then return end

    local pressed = (val == true or val == "true" or val == 1 or val == "1")
    if not pressed then return end -- toggle OFF tidak menjalankan apa-apa

    if not eyReady then return end -- event awal saat load, jangan dijalankan

    runThread(function()
        pcall(proxyHandler, 2, packet)
    end)
end, "onValue")
