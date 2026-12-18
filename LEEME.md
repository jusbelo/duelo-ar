# Duelo AR, versión 0.1 (un solo celular)

## Qué hace
- Cámara en vertical con arma, mira, sonido, 30 balas y recarga.
- Detecta a las personas y separa cabeza, torso, brazos y piernas.
- Daño por bala: cabeza 60, torso 30, pierna 20, brazo 15. Si se ve muy poco del cuerpo: 15.
- El botón "Simular golpe" muestra los bordes rojos y baja tu vida.

Todavía no distingue al rival de otra persona: todos los cuerpos cuentan como blanco.
Eso llega con la versión de dos celulares.

## Paso 1: comprobar que compila (no necesitas pagar Apple)
1. Crea un repositorio privado en GitHub.
2. Descomprime el zip y sube todo el contenido, incluida la carpeta `.github`.
3. Abre la pestaña Actions y espera a que "Compilar" termine.
   - Verde: compila.
   - Rojo: descarga el archivo "registro" y pásaselo a Claude.

GitHub da minutos gratis al mes; las máquinas Mac los gastan más rápido en repositorios privados.

## Paso 2: instalarlo en el iPhone
Recién cuando el paso 1 salga verde: cuenta de desarrollador de Apple, firma y TestFlight.

## Qué probar
1. Persona de pie a 2, 4 y 6 metros: cabeza, torso, brazo y pierna.
2. Persona detrás de un sofá mostrando solo la cabeza o un hombro.
3. Disparar al mueble que la tapa: no debe contar.
4. Dispararle a un cuadro, una foto y un espejo.
5. Poca luz y movimiento rápido.

Anota cuántos tiros fallan en cada caso. Con eso se ajusta la precisión.

## Dónde se ajusta
- Daño por zona: `DueloCore/Sources/DueloCore/HitEngine.swift`
- Balas, vida y cadencia: `App/GameModel.swift`
