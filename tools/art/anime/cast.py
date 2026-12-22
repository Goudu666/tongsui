"""日漫脸的人。face 里的长度是毫米、角度是度、倍数是倍数；意思见 head.py 的 Face。"""
CAST = {
    # 阿蘅：鹅蛋脸收到一个小尖颏，杏眼、外眦上挑、双眼皮；眉细而平，唇有颜色
    "mei_young": dict(base="girl", body="mei_young", tall=1.66, heads=7.25, skin="#FBE3D6", shade="#D98F86", hair="#2A1B1E", lip="#D9656B", blush=.55,
                      iris=("#3A1420", "#A83A4A", "#F2A08C"),
                      figure=dict(shoulder=.15, chest=.10, neck=.16, hands=.10),
                      face=dict(cheek=.985, jaw=.95, chin_side=.93, chin=.96, long=3.5, tilt=5, eye_w=1.05, eye_h=.88, eye_low=.90, iris=.93, eye_y=1.0, nose_y=-1.0, mouth_y=-1.5, mouth_w=1.12, brow_y=-2)),
    # 小满：长一点的脸、下颌有角，凤眼窄长，眉粗而近眼
    "qing_young": dict(base="boy", body="qing_young", tall=1.76, heads=7.35, skin="#F6D9C6", shade="#CE8878", hair="#1B1E28", lip="#C98A7C", blush=.15,
                       iris=("#10262E", "#2F7F86", "#9FE3D2"),
                       figure=dict(shoulder=.10, chest=.10, neck=.12, hands=.08),
                       face=dict()),
}
