# 一辈子的线，和没告诉 TA 的事

写给要加「跨几十年、隔着两个人」的剧情的人。三样东西：`arc` 保证这一步一定来，`requires.ta` 看对方走到了哪儿，`secrets.yaml` 管 TA 当时看见多少。三样都只用在各自的事（`solo`）上，主线和默契的事照旧。

## 一、`arc`：一定来的一步

随机事一天至多一件、七成机会，抽到哪件看运气。跨着几十年的线不能靠它：第二步没抽到，第四步就没了来由。

```yaml
- id: wt_yard_shoes
  kind: solo
  arc: yard.1          # <线>.<第几步>
  stage: childhood
  requires: { minAge: 7, maxAge: 10, flags: [ born_yard ] }
```

- 不进随机池，另排一格（`WorldState.fate.arc`）。那天原来有什么照旧，这是多出来的一件，所以一条线一个阶段至多一步。
- 同一个 `arc` 可以写几个版本，碰上一个，别的就不来了。够条件的不止一件时先来 `weight` 大的，一样大的抽一个。
- 没写 `when` 的从傍晚起才来，把上学上班的钟点让出来；写了的照 `when`。人不在、睡早了没碰上，明天还来。
- 岁数的段留够两三个日子：青年一个日子一年，中年三年，老年五年。
- 不写 `where`、`hint`：不用人走到哪儿去找。

## 二、`requires.ta`：对方走到了哪儿

```yaml
requires: { minAge: 24, maxAge: 29, flags: [ born_yard ], ta: { flags: [ rx_wt_yard_paid ] } }
```

`flags`、`notFlags` 看自己，`ta` 里的看对方。一头选了，另一头几年以后碰上，两个真人才有得聊。一个人过的时候电脑扮的 TA 也会选，照样接得上。

对方走了以后标记还在。要对方在场的，另写 `alone: false`。

## 三、`content/secrets.yaml`：没告诉 TA 的事

各自的事选完，另一边会看见「TA 遇到了什么，选了什么」。有些事这么一说就穿了，登记在这儿：

```yaml
- id: yard_paid
  events: [ wt_yard_pay ]
  options: [ pay ]                 # 选了这几项才算瞒着
  line: "……{name}……{ta}……"        # 走完以后写的那句，44 字以内
  knew: rx_wt_yard_knew            # 对方自己碰上了，对方身上的标记
  told: rx_wt_yard_said            # 自己说了，自己身上的标记
```

- 当时 TA 只看见「小满有件事，没跟你说。」发出去的那条日志是 `kind: hush`，不带哪件事、选了什么、几点几分以外的任何东西。
- 知道了以后（`knew` 或 `told`），再连上来长卷里就不遮了。
- 走完一辈子，「一生」那张纸底下多一张「没告诉 TA 的事」。TA 到最后也不知道的先折着，自己点开。
- 存档一个字不少，遮的只是发出去的那份（`server/src/secret.ts`）。`knew`、`told` 都不写的，就是到走也没说。
- `line` 只说事，不说好坏，不替谁解释为什么。

协议号和存档版本都没动：老客户端不认识 `hush`，什么也不提示。
