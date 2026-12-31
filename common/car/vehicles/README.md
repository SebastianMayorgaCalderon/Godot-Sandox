# Vehículos

Modelos de **Free Low Poly Vehicles Pack**, de Raphael Gonçalves (RGS_Dev):
https://rgsdev.itch.io/free-low-poly-vehicles-pack

Licencia CC0 (`LICENSE.txt`): se pueden usar, cambiar y vender sin dar crédito.

## Cambiar el carro

- **Jugando:** en las pistas de prueba, C pasa al siguiente.
- **Para siempre:** abre `common/car/car_model.tscn`, selecciona **CarModel** y arrastra otro `.fbx` a **Vehicle**.

Esto solo cambia cómo se ve. Todos se manejan igual y chocan con la misma caja.
El autobús, los camiones, la limusina, el camión de bomberos y el monster truck son más grandes que esa
caja, así que no salen con C. Sirven para el tráfico de la ciudad.

## Agregar un modelo propio

- Cada llanta debe ser una malla separada con `wheel` en el nombre. Las que giran con el volante también llevan `front`.
- El suelo está en Y = 0.
- **Vehicle Scale** cambia el tamaño y **Vehicle Turn** lo gira si mira para otro lado.
