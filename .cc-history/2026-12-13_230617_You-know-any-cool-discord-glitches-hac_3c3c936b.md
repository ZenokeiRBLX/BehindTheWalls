# Claude Code Session

| Field | Value |
|---|---|
| **Project** | `c:\Users-donte\Documents\BehindTheWalls` |
| **Session ID** | `3c3c936b-e1a8-496a-a182-15654ed91de0` |
| **Working Dir** | `c:\Users\donte\Documents\BehindTheWalls` |
| **Started** | 12/13/2026, 11:06:17 PM |
| **Last Updated** | 12/13/2026, 11:13:51 PM |
| **Messages** | 18 |

---

## User <sup>12/13/2026, 11:06:17 PM</sup>

You know any cool discord glitches / hacks / tricks I know there was a cool way to @ someone in an ivisble message once and like hide texts and stuff I wanna prank my freind


---

## Assistant <sup>12/13/2026, 11:06:41 PM</sup>


---

## Assistant <sup>12/13/2026, 11:06:49 PM</sup>

Yes, there are a few, though I can't check which ones still work today, since Discord patches these now and then.

**The invisible @ / hidden text one you're thinking of**

It abuses spoiler tags. You put about 200 empty spoilers (`||​||` with a zero-width space inside) after your visible message. Discord stops rendering the message partway through, so anything after them is hidden but still counts.

- **Hidden ping:** `nice weather today` + the spoiler wall + `@friend`. They get pinged by a message with no visible mention.
- **Hidden embed:** `look at this cute cat` + the spoiler wall + a link. The link text is hidden but the embed still shows, which makes it the classic rickroll setup.

This PowerShell line copies the spoiler wall to your clipboard:

```powershell
('||' + [char]0x200B + '||') * 200 | Set-Clipboard
```

Paste it between your visible text and the hidden part. It's 1,000 characters, so you have about 1,000 left for the rest.

**Other good prank material**

- **Fake system text:** `-# This message was deleted by a moderator` renders as small grey subtext.
- **Fake countdown:** `your account will be suspended <t:1798000000:R>` shows a live "in 3 days" timer. Use any Unix timestamp.
- **Masked link:** `[homework answers](https://your-rickroll-link)` shows only the text as the link.
- **Blank message:** `_ _` sends a message that looks empty.
- **Silent message:** start a message with `@silent` and it sends with no notification, good for sneaking messages into a chat.
- **Ghost ping:** @ them, then delete the message right away. They get the notification and find nothing there.
- **Blank nickname:** set your nickname to the Hangul filler character (U+3164) and your name looks empty.

**Handy non-prank tricks**

- `s/typo/fix` edits your last message, sed-style.
- `+:skull:` reacts to the last message with that emoji.
- `<https://link>` posts a link without the embed.
- Up arrow edits your last message.

Keep the hidden embed to harmless links like a rickroll: scammers use the same trick, so mods in bigger servers may delete it on sight.


---

## User <sup>12/13/2026, 11:07:19 PM</sup>

Gicve me a few cool ones


---

## Assistant <sup>12/13/2026, 11:07:54 PM</sup>


---

## Assistant <sup>12/13/2026, 11:08:00 PM</sup>

Here are five more. Same caveat as before: I can't test them, and Discord patches these now and then.

1. **Fake "only you can see this" message.** It copies the footer on real bot messages, and the "Dismiss" link goes wherever you want:
   ```
   You have been reported for being too cringe.
   -# 👁 Only you can see this • [Dismiss message](https://your-rickroll-link)
   ```

2. **Coloured text.** Discord supports ANSI colour codes in code blocks, but you need a special escape character you can't type. This copies a ready-made bold red message to your clipboard:
   ````powershell
   $e = [char]27; ('```ansi' + "`n${e}[1;31mYOU HAVE BEEN HACKED${e}[0m`n" + '```') | Set-Clipboard
   ````
   Swap `31` for another colour: 32 green, 33 yellow, 34 blue, 35 pink, 36 cyan. It works on desktop; mobile may show it plain.

3. **Backwards message.** An invisible "right-to-left" character at the start makes the whole message render reversed:
   ```powershell
   "$([char]0x202E)why is my keyboard broken" | Set-Clipboard
   ```

4. **Bubble wrap.** A grid of spoilers that people have to click one by one. Hide a single different word in it:
   ```
   ||pop||||pop||||pop||||pop||
   ||pop||||pop||||lol||||pop||
   ||pop||||pop||||pop||||pop||
   ```

5. **Fake broken mentions.** `<@1>` renders as `@unknown-user` and `<#1>` as `#unknown`, so `<@1> told me what you did` looks like a deleted account pinged them.


---

## User <sup>12/13/2026, 11:08:00 PM</sup>

to copy paste


---

## Assistant <sup>12/13/2026, 11:08:46 PM</sup>


---

## Assistant <sup>12/13/2026, 11:08:51 PM</sup>

<details>
<summary>Tool: <code>PowerShell</code></summary>

```json
{
  "command": "$dir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'discord-tricks'\nif (Test-Path $dir) {\n    \"EXISTS: $dir\"\n    Get-ChildItem $dir | Select-Object Name, Length\n} else {\n    New-Item -ItemType Directory -Path $dir | Out-Null\n    $enc = New-Object System.Text.UTF8Encoding($false)\n    $zw = [string][char]0x200B\n    $esc = [string][char]27\n    $rlo = [string][char]0x202E\n    $tick = '```'\n    $wall = ('||' + $zw + '||') * 200\n    [IO.File]::WriteAllText((Join-Path $dir '1-hidden-ping-wall.txt'), $wall, $enc)\n    $red = $tick + 'ansi' + \"`n\" + $esc + '[1;31mYOU HAVE BEEN HACKED' + $esc + '[0m' + \"`n\" + $tick\n    [IO.File]::WriteAllText((Join-Path $dir '2-red-text.txt'), $red, $enc)\n    $back = $rlo + 'why is my keyboard broken'\n    [IO.File]::WriteAllText((Join-Path $dir '3-backwards.txt'), $back, $enc)\n    Get-ChildItem $dir | ForEach-Object {\n        $t = [IO.File]::ReadAllText($_.FullName)\n        \"{0} chars={1} first={2}\" -f $_.Name, $t.Length, [int]$t[0]\n    }\n    $dir\n}",
  "description": "Create a discord-tricks folder on the Desktop with three ready-to-paste text files and verify their contents"
}
```

</details>


---

## User <sup>12/13/2026, 11:08:52 PM</sup>

<details>
<summary>Tool Result</summary>

```
1-hidden-ping-wall.txt chars=1000 first=124
2-red-text.txt chars=43 first=96
3-backwards.txt chars=26 first=8238
C:\Users\donte\Desktop\discord-tricks
```

</details>


---

## Assistant <sup>12/13/2026, 11:08:58 PM</sup>


---

## Assistant <sup>12/13/2026, 11:08:58 PM</sup>

Three of them need invisible characters that don't survive being copied out of this chat, so I put those in text files in a new `discord-tricks` folder on your Desktop: `C:\Users\donte\Desktop\discord-tricks`. Open a file, press Ctrl+A then Ctrl+C, and paste into Discord. I checked the files contain the right characters, but haven't tested any of this in Discord itself.

- **`1-hidden-ping-wall.txt`** is the spoiler wall for the hidden ping. Type your visible message, paste the wall, then type the `@friend` or link after it.
- **`2-red-text.txt`** is the bold red "YOU HAVE BEEN HACKED" block. You can change the words between `[1;31m` and the next odd-looking character.
- **`3-backwards.txt`** is the reversed "why is my keyboard broken" message. To use your own words, keep the invisible first character and retype the rest.

The rest copy straight from here:

**Fake "only you can see this"** (swap in your own link)
```
You have been reported for being too cringe.
-# 👁 Only you can see this • [Dismiss message](https://your-rickroll-link)
```

**Fake deleted message**
```
-# This message was deleted by a moderator
```

**Fake countdown**
```
your account will be suspended <t:1798000000:R>
```

**Bubble wrap**
```
||pop||||pop||||pop||||pop||
||pop||||pop||||lol||||pop||
||pop||||pop||||pop||||pop||
```

**Fake broken mention**
```
<@1> told me what you did
```

**Blank message**
```
_ _
```


---

## User <sup>12/13/2026, 11:12:47 PM</sup>

any more?


---

## Assistant <sup>12/13/2026, 11:13:38 PM</sup>


---

## Assistant <sup>12/13/2026, 11:13:43 PM</sup>

<details>
<summary>Tool: <code>PowerShell</code></summary>

```json
{
  "command": "$dir = Join-Path ([Environment]::GetFolderPath('Desktop')) 'discord-tricks'\n$enc = New-Object System.Text.UTF8Encoding($false)\n$esc = [string][char]27\n$tick = '```'\n$colors = 31, 33, 32, 36, 34, 35\n$text = 'you have been blessed by the rainbow'\n$i = 0\n$body = ''\nforeach ($ch in $text.ToCharArray()) {\n    if ($ch -eq ' ') { $body += ' ' } else { $body += $esc + '[1;' + $colors[$i % $colors.Count] + 'm' + $ch; $i++ }\n}\n$rainbow = $tick + 'ansi' + \"`n\" + $body + $esc + '[0m' + \"`n\" + $tick\n$banner = $tick + 'ansi' + \"`n\" + $esc + '[1;37;41m ERROR ' + $esc + '[0m ' + $esc + '[1;31mfriendship.exe has stopped working' + $esc + '[0m' + \"`n\" + $tick\n$files = [ordered]@{ '4-rainbow-text.txt' = $rainbow; '5-error-banner.txt' = $banner }\nforeach ($name in $files.Keys) {\n    $path = Join-Path $dir $name\n    if (Test-Path $path) { \"SKIPPED existing $name\" } else { [IO.File]::WriteAllText($path, $files[$name], $enc) }\n}\nGet-ChildItem $dir | ForEach-Object {\n    $t = [IO.File]::ReadAllText($_.FullName)\n    \"{0} chars={1} esc={2}\" -f $_.Name, $t.Length, @($t.ToCharArray() | Where-Object { [int]$_ -eq 27 }).Count\n}",
  "description": "Add a rainbow text file and a fake error banner file to the discord-tricks folder and verify them"
}
```

</details>


---

## User <sup>12/13/2026, 11:13:44 PM</sup>

<details>
<summary>Tool Result</summary>

```
1-hidden-ping-wall.txt chars=1000 esc=0
2-red-text.txt chars=43 esc=2
3-backwards.txt chars=26 esc=0
4-rainbow-text.txt chars=262 esc=31
5-error-banner.txt chars=79 esc=4
```

</details>


---

## Assistant <sup>12/13/2026, 11:13:51 PM</sup>


---

## Assistant <sup>12/13/2026, 11:13:51 PM</sup>

Yes. I added two more files to the `discord-tricks` folder on your Desktop, and the rest copy straight from here. As before, these are untested in Discord itself.

**New files** (open, Ctrl+A, Ctrl+C, paste)
- **`4-rainbow-text.txt`** is "you have been blessed by the rainbow" with every letter a different colour.
- **`5-error-banner.txt`** is a fake error bar reading "ERROR friendship.exe has stopped working".

**Fake hacker terminal** (red and green lines, no special characters needed)
````
```diff
- ACCESS DENIED
- ACCESS DENIED
+ ACCESS GRANTED
+ downloading search_history.zip ... 100%
```
````

**Fake slash command** (renders as a blue clickable command chip)
```
click this to fix it </delete-account:1>
```

**Impossible timestamps**
```
i sent this message <t:0:R>
```
```
your ban expires <t:8640000000000:F>
```
The first should show about 57 years ago, and the second a date in the year 275760.

**Giant spoiler**
```
# ||you clicked it||
```

**Letter-by-letter spoiler** (they have to click every letter)
```
||y||||o||||u|| ||f||||e||||l||||l|| ||f||||o||||r|| ||i||||t||
```

**Big block letters**
```
🇧 🇷 🇺 🇭
```

**Text-to-speech** (reads your message out loud to everyone in the channel, if the server allows it)
```
/tts hello i am inside your walls
```

There is also an easter egg that isn't a prank: press Ctrl+/ to open the keyboard shortcuts list, then press `H`, `H`, right arrow, `N`, `K`. It should play a hidden animation and sound.


---
