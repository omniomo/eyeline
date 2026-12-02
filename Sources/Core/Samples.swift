import Foundation

// MARK: - 示例讲稿
//
// 第一次打开时的那一份，按界面的语言给（ScriptStore.sample）。八种语言说的是同一件事：
// 按播放、看着摄像头下面那一点、念错了从句首重念、空格暂停、括号里的字不念。

enum Samples {
    static let all: [String: String] = [
        "en": english, "zh-Hans": chinese, "zh-Hant": traditional, "ja": japanese,
        "ko": korean, "fr": french, "de": german, "es": spanish,
    ]

    static let chinese = """
    # 试一试 Eyeline

    按右下角的播放键，然后把下面这几句念出来。
    字会跟着你的声音往前走，你只要一直看着摄像头下面那一点。
    在镜头里，你就是在看着屏幕前的人。//
    念错了也没关系，从这句的开头重新念，它会自己跳回来。
    想停一下，按空格。想退回一句，按左方向键。
    （括号里的字是写给自己看的，不用念。）
    最后一句念完，这条字幕会收回到摄像头里。
    """

    static let english = """
    # Try Eyeline

    Press play in the corner, then read these lines out loud.
    The words move with your voice, so you can keep your eyes right under the camera.
    On camera, you are looking straight at the person watching. //
    If you trip over a line, just start it again from the top, and it jumps back with you.
    To pause, press Space. To go back a line, press the left arrow.
    (Words in brackets are notes for you. You don't read them.)
    When you finish the last line, the ribbon slides back into the camera.
    """

    static let traditional = """
    # 試試 Eyeline

    按右下角的播放鍵，然後把下面這幾句念出來。
    字會跟著你的聲音往前走，你只要一直看著相機下面那一點。
    在鏡頭裡，你就是在看著螢幕前的人。//
    念錯了也沒關係，從這句的開頭重新念，它會自己跳回來。
    想停一下，按空白鍵。想退回一句，按左方向鍵。
    （括號裡的字是寫給自己看的，不用念。）
    最後一句念完，這條字幕會收回到相機裡。
    """

    static let japanese = """
    # Eyeline を試してみよう

    右下の再生ボタンを押して、次の文を声に出して読んでみてください。
    文字は声に合わせて進むので、目はずっとカメラの下の点を見ていれば大丈夫です。
    画面の向こうの人には、まっすぐ見つめているように映ります。//
    読み間違えても大丈夫。その文の頭から読み直せば、ちゃんと戻ってきます。
    少し止まりたいときはスペースキー。一文戻りたいときは左矢印キー。
    （かっこの中は自分用のメモなので、読まなくて大丈夫です。）
    最後の文を読み終えると、この字幕はカメラの中へ戻っていきます。
    """

    static let korean = """
    # Eyeline 써 보기

    오른쪽 아래 재생 버튼을 누르고, 아래 문장을 소리 내어 읽어 보세요.
    글자가 목소리를 따라 움직이니까, 눈은 카메라 아래 점만 보고 있으면 돼요.
    영상 속에서는 보는 사람과 눈을 맞추고 있는 거예요. //
    틀려도 괜찮아요. 그 문장 처음부터 다시 읽으면 알아서 따라와요.
    잠깐 멈추려면 스페이스, 한 줄 돌아가려면 왼쪽 화살표를 누르세요.
    (괄호 안의 글은 나를 위한 메모라서 읽지 않아도 돼요.)
    마지막 문장을 다 읽으면 이 자막이 카메라 속으로 돌아가요.
    """

    static let french = """
    # Essaie Eyeline

    Appuie sur lecture dans le coin, puis lis ces lignes à voix haute.
    Les mots avancent avec ta voix, alors garde les yeux juste sous la caméra.
    À l’image, tu regardes droit dans les yeux la personne qui te regarde. //
    Si tu butes sur une phrase, reprends-la depuis le début, et le texte revient avec toi.
    Pour faire une pause, appuie sur Espace. Pour revenir d’une ligne, appuie sur la flèche gauche.
    (Les mots entre parenthèses sont des notes pour toi. Tu ne les lis pas.)
    Quand tu finis la dernière ligne, le bandeau rentre dans la caméra.
    """

    static let german = """
    # Probier Eyeline aus

    Drück unten rechts auf Abspielen und lies diese Zeilen laut vor.
    Der Text folgt deiner Stimme, also bleib mit dem Blick einfach direkt unter der Kamera.
    Im Video schaust du der Person, die zusieht, direkt in die Augen. //
    Wenn du dich versprichst, fang den Satz einfach von vorn an, und der Text springt mit zurück.
    Für eine Pause drück die Leertaste. Eine Zeile zurück geht mit dem Pfeil nach links.
    (Wörter in Klammern sind Notizen für dich. Die liest du nicht vor.)
    Wenn du die letzte Zeile gelesen hast, gleitet die Leiste zurück in die Kamera.
    """

    static let spanish = """
    # Prueba Eyeline

    Pulsa reproducir en la esquina y lee estas líneas en voz alta.
    Las palabras avanzan con tu voz, así que puedes mirar justo debajo de la cámara.
    En el vídeo, miras directamente a quien te está viendo. //
    Si te trabas, empieza la frase otra vez desde el principio y el texto vuelve contigo.
    Para hacer una pausa, pulsa Espacio. Para volver una línea, pulsa la flecha izquierda.
    (Las palabras entre paréntesis son notas para ti. No se leen.)
    Cuando termines la última línea, la cinta vuelve a la cámara.
    """
}
