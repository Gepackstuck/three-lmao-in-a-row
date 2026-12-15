# Модели автомата и фишек

Игра загружает эти GLB напрямую. Файлы содержат геометрию, нормали, UV, физические материалы и иерархию деталей; их можно открыть в Blender или другом редакторе glTF.

- `arcade_cabinet.glb` — корпус и панели автомата, крепёж, бортики, кнопки, монетоприёмник.
- `mechanical_lever.glb` — механизм, `LeverArmPivot` и `LeverKnob`; эти имена используются анимацией и вводом.
- `ruby_crown.glb`, `sapphire_cushion.glb`, `emerald_trillion.glb`, `golden_seal.glb`, `amethyst_kite.glb`, `amber_ring.glb` — шесть фишек. `EnamelCrown` используется для динамической окраски, `MetalGirdle` и остальные детали сохраняют свои материалы.

Параметрические исходники находятся в `scripts/presentation/model_geometry.gd`, `piece_meshes.gd`, `machine_cabinet.gd`, `lever_visual_3d.gd`.

Для генерации всех восьми GLB из исходников:

```sh
godot --headless --path . --script res://tools/export_models.gd
godot --headless --path . --editor --import --quit
```

Экспортёр перезаписывает GLB. Для сохранения правок из внешнего редактора оставьте изменённые GLB и не запускайте повторную генерацию. Сохраняйте имена интерактивных узлов рычага и короны фишек.
