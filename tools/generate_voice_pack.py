"""Generate Broadcast-Mastered BWF Umpire (en-US-ChristopherNeural) & Dual-Caster Vietnamese Sports Booth (BLV Nam Minh + BLV Hoai My) OGG pack."""
import asyncio
import json
from pathlib import Path
import subprocess
import tempfile

import edge_tts

OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "audio" / "voices"
OUT_DIR.mkdir(parents=True, exist_ok=True)

UMPIRE_VOICE = "en-US-ChristopherNeural"
CASTER_M = "vi-VN-NamMinhNeural"   # BLV Nam Minh (Play-by-play hype caster)
CASTER_F = "vi-VN-HoaiMyNeural"    # BLV Hoai My (Sharp expressive co-caster)

# (stem, voice, rate, pitch, role, spoken_text)
# role: "ump" | "blv_m" | "blv_f"
LINES = [
    # --- 12 BWF Official Umpire Calls (Authority Neural + Stadium PA EQ) ---
    ("ump_love_all", UMPIRE_VOICE, "+2%", "-3Hz", "ump", "Love all. Play!"),
    ("ump_service_over", UMPIRE_VOICE, "+4%", "-2Hz", "ump", "Service over!"),
    ("ump_out", UMPIRE_VOICE, "+8%", "+0Hz", "ump", "Out!"),
    ("ump_fault_net", UMPIRE_VOICE, "+6%", "-2Hz", "ump", "Fault! Net!"),
    ("ump_fault_short", UMPIRE_VOICE, "+4%", "-2Hz", "ump", "Fault! Short service!"),
    ("ump_fault_box", UMPIRE_VOICE, "+4%", "-2Hz", "ump", "Fault! Wrong service court!"),
    ("ump_fault_under", UMPIRE_VOICE, "+4%", "-2Hz", "ump", "Fault! Under the net!"),
    ("ump_deuce", UMPIRE_VOICE, "+0%", "+0Hz", "ump", "Deuce!"),
    ("ump_set_point", UMPIRE_VOICE, "+2%", "+2Hz", "ump", "Game point!"),
    ("ump_match_point", UMPIRE_VOICE, "-2%", "+2Hz", "ump", "Match point!"),
    ("ump_game_set", UMPIRE_VOICE, "+2%", "+0Hz", "ump", "Game!"),
    ("ump_game_match", UMPIRE_VOICE, "-4%", "-2Hz", "ump", "Game, set, and match!"),

    # --- Match Start (3 variants) ---
    ("blv_start_1", CASTER_M, "+17%", "+7Hz", "blv_m", "Khán đài đang nóng hừng hực rồi anh em ơi! Trận đại chiến chính thức bắt đầu!"),
    ("blv_start_2", CASTER_F, "+15%", "+6Hz", "blv_f", "Chào mừng quý vị tới nhà thi đấu! Hai tay vợt đều đang cực kỳ sung sức, hứa hẹn màn đôi công mãn nhãn!"),
    ("blv_start_3", CASTER_M, "+16%", "+6Hz", "blv_m", "Cả hai đều không giấu giếm ý định đánh phủ đầu ngay từ pha giao cầu đầu tiên! Lên nào!"),

    # --- Tournament Final (2 variants) ---
    ("blv_final_1", CASTER_M, "+18%", "+8Hz", "blv_m", "Trận chung kết trong mơ đã tới! Chỉ còn một bước nữa thôi để chạm tay vào chiếc cúp vô địch!"),
    ("blv_final_2", CASTER_F, "+16%", "+7Hz", "blv_f", "Không khí chung kết nghẹt thở quá anh ơi! Áp lực đè nặng lên từng đường cầu rồi!"),

    # --- Ace (3 variants) ---
    ("blv_ace_1", CASTER_M, "+20%", "+9Hz", "blv_m", "Chết đứng rồi! Cú giao cầu quá hiểm, đối thủ chẳng kịp nhúc nhích luôn!"),
    ("blv_ace_2", CASTER_F, "+18%", "+8Hz", "blv_f", "Ái chà! Giao một quả ăn điểm trực tiếp quá sắc bén anh ơi!"),
    ("blv_ace_3", CASTER_M, "+19%", "+8Hz", "blv_m", "Quá gọn gàng! Vừa tung vợt giao cầu xong là bỏ túi ngay một điểm!"),

    # --- Smash & Jump Smash (5 variants) ---
    ("blv_smash_1", CASTER_M, "+22%", "+10Hz", "blv_m", "Bùm! Quả đập cháy sân, cắm thẳng xuống vạch biên!"),
    ("blv_smash_2", CASTER_F, "+20%", "+9Hz", "blv_f", "Ối giời ơi! Lực cổ tay kinh khủng thật, cầu đi như đạn bắn vậy!"),
    ("blv_smash_3", CASTER_M, "+21%", "+10Hz", "blv_m", "Đập quá gắt! Không cho đối thủ một giây nào để thở luôn!"),
    ("blv_smash_4", CASTER_F, "+18%", "+8Hz", "blv_f", "Cú vung vợt gọn lỏn mà uy lực thế này thì ai mà đỡ nổi anh ơi!"),
    ("blv_smash_5", CASTER_M, "+20%", "+9Hz", "blv_m", "Bật nhảy cực kỳ thanh thoát! Đập chéo sân thẳng vào góc chết!"),

    # --- Monster >400 km/h Smash (3 variants) ---
    ("blv_400_1", CASTER_M, "+24%", "+12Hz", "blv_m", "Trời đất ơi! Trên bốn trăm cây số một giờ! Xé rách không khí luôn rồi!"),
    ("blv_400_2", CASTER_F, "+22%", "+11Hz", "blv_f", "Kinh hoàng thật sự! Quả cầu bay nhanh đến mức mắt thường còn không kịp nhìn!"),
    ("blv_400_3", CASTER_M, "+23%", "+11Hz", "blv_m", "Siêu thanh rồi anh em ơi! Một cú nã đại bác rung chuyển cả nhà thi đấu!"),

    # --- Drop Shot (3 variants) ---
    ("blv_drop_1", CASTER_M, "+16%", "+6Hz", "blv_m", "Úi giời ơi! Bỏ nhỏ sát sạt mép lưới, ngọt như mía lùi luôn!"),
    ("blv_drop_2", CASTER_F, "+16%", "+7Hz", "blv_f", "Cổ tay dẻo thật sự! Gạt nhẹ một cái là đối thủ chới với ngay!"),
    ("blv_drop_3", CASTER_M, "+17%", "+7Hz", "blv_m", "Rất quái! Giả vờ đập mạnh rồi cắt nhỏ cực kỳ tinh tế!"),

    # --- Net Kill (3 variants) ---
    ("blv_netkill_1", CASTER_M, "+22%", "+10Hz", "blv_m", "Chụp gọn trên lưới! Rình sẵn rồi vả một phát hết đường về!"),
    ("blv_netkill_2", CASTER_F, "+19%", "+8Hz", "blv_f", "Sát thủ trên lưới là đây chứ đâu! Phản xạ quá sắc bén!"),
    ("blv_netkill_3", CASTER_M, "+20%", "+9Hz", "blv_m", "Hở lưới một tẹo thôi là trả giá ngay lập tức! Quá lạnh lùng!"),

    # --- Long Intense Rally (4 variants) ---
    ("blv_rally_1", CASTER_M, "+20%", "+9Hz", "blv_m", "Rất gắt! Hai bên ăn miếng trả miếng điên cuồng, không ai chịu nhường ai!"),
    ("blv_rally_2", CASTER_F, "+18%", "+8Hz", "blv_f", "Ôi trời ơi bền sức thật sự! Khán đài đang nín thở theo từng đường cầu!"),
    ("blv_rally_3", CASTER_M, "+21%", "+10Hz", "blv_m", "Căng như dây đàn luôn rồi! Pha giằng co đẳng cấp quốc tế!"),
    ("blv_rally_4", CASTER_F, "+19%", "+9Hz", "blv_f", "Chạy khắp mặt sân mà vẫn cứu được hết! Quá lì lợm anh ơi!"),

    # --- Net Cord Lucky Roll (3 variants) ---
    ("blv_cord_1", CASTER_M, "+18%", "+8Hz", "blv_m", "Ái chà! Cầu leo dây lưới rồi lăn tọt sang sân kia, quá đỏ luôn!"),
    ("blv_cord_2", CASTER_F, "+16%", "+7Hz", "blv_f", "Cú chạm mép lưới đầy duyên nợ! Đối thủ chỉ biết cười trừ thôi!"),
    ("blv_cord_3", CASTER_M, "+17%", "+7Hz", "blv_m", "Ui may thế! Mép lưới vừa tặng miễn phí một pha cầu không thể đỡ!"),

    # --- Out / Net Miss (6 variants) ---
    ("blv_out_1", CASTER_M, "+15%", "+4Hz", "blv_m", "Ôi tiếc thế! Dư đúng một sợi tóc ra ngoài vạch vôi!"),
    ("blv_out_2", CASTER_F, "+14%", "+4Hz", "blv_f", "Lực hơi mạnh tay một tẹo, cầu bay lố biên mất rồi!"),
    ("blv_out_3", CASTER_M, "+15%", "+5Hz", "blv_m", "Chệch khung một chút xíu thôi, suýt nữa thì thành siêu phẩm!"),
    ("blv_miss_1", CASTER_F, "+14%", "+3Hz", "blv_f", "Rúc lưới rồi! Pha xử lý hơi vội vàng một chút!"),
    ("blv_miss_2", CASTER_M, "+14%", "+3Hz", "blv_m", "Ấy dà, thiếu đúng một tẹo độ cao để qua lưới!"),
    ("blv_miss_3", CASTER_F, "+15%", "+4Hz", "blv_f", "Cầu mắc lưới mất rồi! Áp lực đang khiến tay vợt hơi nóng vội!"),

    # --- Bespoke Hero Skill Reactions (10 Archetype-Aware Lines!) ---
    ("blv_sk_pow_1", CASTER_M, "+23%", "+11Hz", "blv_m", "Bùng nổ rồi! Tuyệt kỹ tung ra, mặt sân như muốn nứt toác!"),
    ("blv_sk_pow_2", CASTER_F, "+21%", "+10Hz", "blv_f", "Cẩn thận! Luồng uy lực kinh thiên động địa đang ập tới rồi anh ơi!"),
    ("blv_sk_pow_3", CASTER_M, "+22%", "+10Hz", "blv_m", "Ra chiêu cực gắt! Không biết đối thủ xoay sở kiểu gì đây!"),
    ("blv_sk_od_1", CASTER_M, "+23%", "+11Hz", "blv_m", "Biến hình rồi!! Long Thần giác tỉnh, tốc độ và sức mạnh tăng vọt luôn!"),
    ("blv_sk_od_2", CASTER_F, "+21%", "+10Hz", "blv_f", "Ôi trời ơi khí thế ngùn ngụt! Đối thủ coi chừng cơn bão sấm sét này!"),
    ("blv_sk_blink", CASTER_M, "+24%", "+12Hz", "blv_m", "Dịch chuyển tức thời!! Tốc biến xuyên cả sân cứu quả cầu không tưởng!"),
    ("blv_sk_clone", CASTER_F, "+22%", "+11Hz", "blv_f", "Trời ơi ảo quá anh ơi! Ba quả cầu bay cùng lúc về ba góc sân, đỡ kiểu gì đây?!"),
    ("blv_sk_portal", CASTER_M, "+23%", "+11Hz", "blv_m", "Cổng không gian!! Quả cầu vừa chui vào hố đen rồi rơi thẳng từ trên trời xuống!"),
    ("blv_sk_domain", CASTER_F, "+20%", "+9Hz", "blv_f", "Khống chế toàn bộ mặt sân luôn rồi! Tuyệt kỹ quá dị, đối thủ gần như bị khóa cứng!"),
    ("blv_sk_phoenix", CASTER_M, "+23%", "+11Hz", "blv_m", "Phượng Hoàng tung cánh!! Cứu quả cầu ngay sát mặt đất, thần kỳ không thể tin nổi!"),
    ("blv_sk_vampire", CASTER_F, "+20%", "+9Hz", "blv_f", "Hút thẳng nội năng đối thủ về mình! Một nước cờ quá cao tay và hiểm độc!"),

    # --- Skill Clash & Clutch Counter (5 variants) ---
    ("blv_clash_1", CASTER_M, "+24%", "+12Hz", "blv_m", "Va chạm thế kỷ!! Hai tuyệt kỹ đâm sầm vào nhau tóe lửa giữa không trung!"),
    ("blv_clash_2", CASTER_F, "+22%", "+11Hz", "blv_f", "Phản tuyệt kỹ đỉnh cao!! Ăn miếng trả miếng không ai chịu lùi nửa bước!"),
    ("blv_clutch_1", CASTER_M, "+23%", "+11Hz", "blv_m", "Còn cứu được!! Phản xạ siêu nhân là có thật anh em ơi!"),
    ("blv_clutch_2", CASTER_F, "+21%", "+10Hz", "blv_f", "Không thể tin vào mắt mình!! Đỡ gọn cả tuyệt kỹ rồi bật lại ngay lập tức!"),
    ("blv_clutch_3", CASTER_M, "+21%", "+10Hz", "blv_m", "Bản lĩnh quá lì lợm! Tưởng ăn điểm chắc rồi mà vẫn bị hóa giải!"),

    # --- Drama: Deuce, Set Point, Match Point (6 variants) ---
    ("blv_deuce_1", CASTER_M, "+19%", "+9Hz", "blv_m", "Hòa nhau rồi! Điểm cân bằng nghẹt thở, tim đập thình thịch luôn!"),
    ("blv_deuce_2", CASTER_F, "+18%", "+8Hz", "blv_f", "Quá kịch tính! Bây giờ bản lĩnh tâm lý sẽ quyết định tất cả!"),
    ("blv_setpt_1", CASTER_M, "+20%", "+9Hz", "blv_m", "Set point rồi! Chỉ còn đúng một điểm nữa để khép lại ván đấu này!"),
    ("blv_setpt_2", CASTER_F, "+18%", "+8Hz", "blv_f", "Cơ hội vàng để kết thúc sét đấu! Liệu có chớp lấy được không đây?!"),
    ("blv_matchpt_1", CASTER_M, "+21%", "+10Hz", "blv_m", "Match point!! Một điểm nữa thôi là vinh quang gọi tên!"),
    ("blv_matchpt_2", CASTER_F, "+19%", "+9Hz", "blv_f", "Khoảnh khắc cân não nhất cả trận đấu! Cả nhà thi đấu đang đứng bật dậy rồi!"),

    # --- Set Win & Match Win (5 variants) ---
    ("blv_setwin_1", CASTER_M, "+19%", "+8Hz", "blv_m", "Và sét đấu khép lại quá thuyết phục! Màn trình diễn thực sự áp đảo!"),
    ("blv_setwin_2", CASTER_F, "+17%", "+8Hz", "blv_f", "Tuyệt vời! Thắng gọn gàng sét đấu này, lợi thế tinh thần đang lên rất cao!"),
    ("blv_win_1", CASTER_M, "+21%", "+10Hz", "blv_m", "Hết giờ!! Chiến thắng ngoạn mục trong tiếng hò reo vỡ òa của khán đài!"),
    ("blv_win_2", CASTER_F, "+19%", "+9Hz", "blv_f", "Xứng đáng quá anh ơi! Một trận đấu đỉnh cao từ đầu đến cuối, nhà vô địch đích thực!"),
    ("blv_win_3", CASTER_M, "+20%", "+9Hz", "blv_m", "Thật sự mãn nhãn! Chiến thắng đầy cảm xúc và bản lĩnh!"),

    # --- Rare Replay Analyst Reactions (4 TOTALLY DIFFERENT lively remarks, never robotic!) ---
    ("blv_rep_1", CASTER_F, "+16%", "+7Hz", "blv_f", "Nhìn lại pha này mới thấy hết độ ảo diệu của cổ tay! Quá đẳng cấp!"),
    ("blv_rep_2", CASTER_M, "+17%", "+7Hz", "blv_m", "Đúng là siêu phẩm để đời! Quỹ đạo cầu đi gắt thật sự!"),
    ("blv_rep_3", CASTER_F, "+16%", "+6Hz", "blv_f", "Ôi trời ơi, chậm lại mới thấy cú vung vợt nhanh và gọn đến mức nào!"),
    ("blv_rep_4", CASTER_M, "+17%", "+8Hz", "blv_m", "Không còn gì để chê! Góc máy này tôn trọn vẹn khoảnh khắc xuất thần!"),
]


async def synth_one(stem: str, voice: str, rate: str, pitch: str, role: str, text: str, tmp_dir: Path) -> str:
    mp3_path = tmp_dir / f"{stem}.mp3"
    ogg_path = OUT_DIR / f"{stem}.ogg"
    # Retry up to 3 times on transient network hiccup (NO robotic gTTS fallback!)
    last_err = None
    for attempt in range(3):
        try:
            comm = edge_tts.Communicate(text=text, voice=voice, rate=rate, pitch=pitch)
            await comm.save(str(mp3_path))
            if mp3_path.exists() and mp3_path.stat().st_size > 1000:
                last_err = None
                break
        except Exception as exc:
            last_err = exc
            await asyncio.sleep(0.5 * (attempt + 1))
    if last_err is not None:
        raise RuntimeError(f"EdgeNeural failed for {stem}: {last_err}")

    # Studio Broadcast Mastering with ffmpeg:
    # - Umpire: crisp stadium PA bandpass + subtle arena echo + tight dynamics
    # - BLV Booth: warm radio-broadcast vocal presence (+3.5dB @ 2.8kHz, punchy compressor, zero dead silence)
    if role == "ump":
        af = (
            "silenceremove=start_periods=1:start_threshold=-45dB,"
            "highpass=f=185,lowpass=f=6600,"
            "aecho=0.82:0.84:34:0.15,"
            "dynaudnorm=f=100:g=7"
        )
    elif role == "blv_f":
        af = (
            "silenceremove=start_periods=1:start_threshold=-46dB,"
            "highpass=f=110,"
            "equalizer=f=3100:width_type=o:width=1.4:g=3.2,"
            "acompressor=threshold=-16dB:ratio=3.2:attack=8:release=90,"
            "dynaudnorm=f=110:g=9"
        )
    else:
        af = (
            "silenceremove=start_periods=1:start_threshold=-46dB,"
            "highpass=f=85,"
            "equalizer=f=2600:width_type=o:width=1.5:g=3.6,"
            "acompressor=threshold=-16dB:ratio=3.4:attack=8:release=90,"
            "dynaudnorm=f=110:g=9"
        )

    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-i", str(mp3_path),
        "-af", af,
        "-ar", "44100", "-ac", "1",
        "-c:a", "libvorbis", "-q:a", "3",
        str(ogg_path),
    ]
    subprocess.run(cmd, check=True)
    return f"{role}:{voice}"


async def main() -> None:
    # Clean stale legacy voice files first so assets/audio/voices/ stays 100% crisp & exact
    keep_stems = {item[0] for item in LINES}
    for old_f in list(OUT_DIR.glob("*.ogg")) + list(OUT_DIR.glob("*.ogg.import")):
        stem = old_f.name.split(".")[0]
        if stem not in keep_stems:
            old_f.unlink(missing_ok=True)

    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as td:
        tmp = Path(td)
        sem = asyncio.Semaphore(5)

        async def run_job(item):
            async with sem:
                info = await synth_one(*item, tmp)
                print(f"[OK {info}] {item[0]}.ogg")

        await asyncio.gather(*(run_job(item) for item in LINES))

    total_kb = sum(p.stat().st_size for p in OUT_DIR.glob("*.ogg")) / 1024.0
    print(f"DONE: {len(LINES)} studio neural voice clips ({total_kb:.1f} KB total) in {OUT_DIR}")


if __name__ == "__main__":
    asyncio.run(main())
