# 몸 동작 출처

이 폴더의 `.res` 파일은 Adobe Mixamo (https://www.mixamo.com) 의 캐릭터 동작을
이 게임의 몸(Quaternius 모델) 관절에 맞게 바꾼 것입니다.

- 쓴 동작: Fighting Idle, Walking, Running, Running Backward, Left/Right Strafe (Walking),
  Jumping Up, Falling Idle, Falling To Landing, Hit Reaction (2가지), Dying, Dying Backwards,
  Victory (2가지), Victory Idle
- Mixamo 이용 조건: 게임 같은 작품 안에 넣어 쓰는 것은 상업용을 포함해 허용됩니다.
  동작 파일 자체를 따로 나눠 주거나 파는 것은 허용되지 않습니다.
  그래서 원본 FBX 파일은 이 저장소와 게임 어디에도 넣지 않았고, 이 자료를 따로 떼어 쓰는 것도 허용하지 않습니다.
- 다시 만들기: 원본 FBX 를 `_mixamo_src/` (저장소에 올리지 않는 폴더)에 넣고 `tools/mixamo_convert.gd` 실행.

## Quaternius Universal Animation Library (CC0)

- `sprint.res`, `slide.res`, `slide_in.res`, `knockback.res`, `get_up.res`, `guard_break.res`, `die_side.res` 는
  Quaternius 의 Universal Animation Library 1·2 (Standard, https://quaternius.com) 동작을 바꾼 것입니다.
- 쓴 동작: Sprint, Death01 (1편) / Slide_Start, Slide_Loop, Hit_Knockback, LayToIdle, Idle_Shield_Break (2편)
- 라이선스: CC0 1.0 퍼블릭 도메인 (https://creativecommons.org/publicdomain/zero/1.0/). 누구나 자유롭게 쓸 수 있습니다.
- 다시 만들기: 받은 zip 의 `Unreal-Godot/*.glb` 를 `_ual_src/` (저장소에 올리지 않는 폴더)에 넣고 `tools/ual_convert.gd` 실행.
