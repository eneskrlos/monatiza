# Rediseño visual de Monatiza

Especificación de diseño. Imágenes de referencia en esta misma carpeta: `vistas_claro.png` y `vistas_escuro.png`.
Los montos de las imágenes son los del ticket de prueba del plan (R$ 120,27); en la app salen siempre de la base de datos.

## 1. Alcance

Entra:
- Tema de colores de marca para toda la app, claro y oscuro.
- Nueva estructura de tres vistas: inicio, Relatórios y Configurações.
- Barra de navegación inferior con esas tres vistas.

No entra:
- Cambiar reglas de negocio, base de datos, sincronización, IA o lectura de tickets.
- Cambiar la estructura de las demás pantallas (Novo gasto, escáner QR, foto, revisión, Categorias, Regras, bloqueo). Solo heredan los colores.
- El contenido de las pestañas Evolução y Detalhe: solo heredan colores y el nuevo encabezado, pestañas y selector de período.

## 2. Colores

Salen del ícono: banana `#FFC72C` y berenjena `#3A1A5E`. Los demás son tonos neutros derivados de la berenjena.

| Uso | Campo de `FColors` | Claro | Oscuro |
| --- | --- | --- | --- |
| Fondo de pantalla | `background` | `#FAF7FC` | `#1A0D2B` |
| Texto principal | `foreground` | `#1F0F33` | `#F5EFFA` |
| Botón principal, pestaña activa, barras de la gráfica | `primary` | `#3A1A5E` | `#FFC72C` |
| Texto sobre `primary` | `primaryForeground` | `#FFFFFF` | `#3A1A5E` |
| Fondo suave detrás de los íconos y de las barras de la gráfica | `secondary` | `#F1EBF7` | `#3A2557` |
| Ícono sobre fondo suave | `secondaryForeground` | `#3A1A5E` | `#FFC72C` |
| Pista de la barra de IA | `muted` | `#E4DBEE` | `#3E2A57` |
| Texto secundario | `mutedForeground` | `#6B5B7E` | `#B9A9CC` |
| Tarjetas y barra inferior | `card` | `#FFFFFF` | `#281640` |
| Bordes y divisores | `border` | `#E4DBEE` | `#3E2A57` |
| Interruptor apagado | (estilo del Switch) | `#8A7A9C` | `#9A88B0` |

Colores de marca que no son campos de `FColors` (van aparte, por ejemplo en `extensions`):

| Uso | Claro | Oscuro |
| --- | --- | --- |
| Fondo del encabezado | `#FFC72C` | `#281640` |
| Texto del encabezado | `#3A1A5E` | `#F5EFFA` |
| Píldora activa de la barra inferior (fondo / ícono) | `#FFC72C` / `#3A1A5E` | igual |
| Círculo detrás de la monita | `#FFC72C` | igual |

Los campos que no están en la tabla (`error`, `destructive`, `barrier`) conservan los valores actuales de Forui.

Reglas:
- **Nunca texto amarillo sobre fondo claro.** El contraste de `#FFC72C` sobre blanco es 1,56:1 y Android pide 4,5:1 para texto normal. Berenjena sobre banana da 9,04:1.
- La monita solo se dibuja sobre `#FFC72C`: su cara es amarilla y sobre otro color se pierde el dibujo.
- Ningún color escrito a mano en las pantallas: todos salen del tema.

## 3. Medidas comunes

- Margen lateral 20. Separación entre bloques 16 a 20.
- Radios: tarjetas y botones grandes 20, pestañas 12 (contenedor 16), íconos con fondo 10.
- Tarjetas con borde de 1 px, sin sombra.
- Toda zona táctil mide al menos 48 × 48.
- Tipografía actual de la app. Título 28 negrita; total de inicio 36 negrita; total de reportes 32 negrita; texto 16; texto secundario 14; etiquetas de la barra inferior 12. Montos con cifras tabulares.
- El fondo del encabezado llega hasta detrás de la barra de estado; sus íconos deben leerse (oscuros en modo claro, claros en modo oscuro).
- El contenido se desplaza cuando no cabe; la barra inferior queda fija.

## 4. Barra inferior

Tres destinos con ícono y texto: **Início** (house), **Relatórios** (chart-column), **Configurações** (settings). El activo lleva la píldora amarilla y el texto en negrita, para no depender solo del color.
No aparece en las demás pantallas (Novo gasto, escáner, foto, revisión, Categorias, Regras, bloqueo).

## 5. Inicio

De arriba hacia abajo:
1. **Encabezado con la monita** (`assets/images/monita.png`), centrada, en lugar de la palabra "Monatiza". En claro: 224 de ancho sobre el fondo amarillo. En oscuro: 168 dentro de un círculo amarillo de 216. Etiqueta de accesibilidad: "Monatiza".
2. **"Gasto em {mês}"** y el total del mes en curso. Usa el mismo cálculo que ya usa Relatórios para el mes; con cero gastos muestra `R$ 0,00`.
3. **Botón principal "Ler ticket (QR)"**: alto 80, ícono qr-code, flecha a la derecha.
4. **Dos botones iguales** lado a lado, alto 112: "Ler ticket (foto)" (camera) y "Novo gasto" (pencil).
5. **"IA hoje: {usados} de {limite} pedidos"** con su barra. Conserva los umbrales y avisos que ya existen.

Los botones "Relatórios" y "Configurações" salen de esta pantalla porque pasan a la barra inferior.

## 6. Relatórios

1. Encabezado con el título.
2. Pestañas de una sola línea: **Categorias**, **Evolução**, **Detalhe** (antes "Por categoria", "Evolução mensal" y "Detalhe", que se partían en dos líneas).
3. Selector de período: flecha anterior, mes escrito ("dezembro de 2026" en vez de "2026-12"), flecha siguiente y un botón de calendario que abre el actual "Escolher período". Etiquetas de accesibilidad: "Mês anterior", "Próximo mês", "Escolher período". Si hay un rango elegido, muestra las fechas en formato dd/mm/aaaa.
4. **Con gastos** (pestaña Categorias): una tarjeta con "Total do período", el total, y debajo una barra horizontal por categoría, de mayor a menor, con nombre y monto escritos encima. La barra más larga ocupa el 100 % y las demás son proporcionales. Un solo color. La agrupación de categorías es la misma de hoy.
5. **Sin gastos**: monita de 116 en un círculo amarillo de 152, el texto "Nenhum gasto no período." y el botón "Novo gasto", que abre la pantalla que ya existe.

## 7. Configurações

Cuatro grupos, cada uno con su título y una tarjeta de filas (alto mínimo 56, ícono con fondo suave a la izquierda):
1. **Este celular**: nombre del celular (smartphone) y "Editar".
2. **Modo IA**: uso de IA con su barra, y "Modo sem IA" (circle-off) con el interruptor a la derecha.
3. **Celulares vinculados**: el texto "Nenhum celular vinculado ainda." o la lista actual; "Vincular celular" (link, con flecha) y "Sincronizar agora" (refresh-cw).
4. **Dados**: "Categorias" (tags, con flecha), "Regras" (list-checks, con flecha) y "Exportar backup" (share-2).

La flecha indica que se abre otra pantalla. Las filas sin flecha ejecutan la acción en el momento.

## 8. Textos nuevos (pt_BR)

"Início", "Gasto em {mês}", "Total do período", "Categorias" y "Evolução" (pestañas), "Mês anterior", "Próximo mês". Los demás textos no cambian.

## 9. Fuentes oficiales

- Barra de navegación, de tres a cinco destinos: https://developer.android.com/design/ui/mobile/guides/layout-and-content/layout-and-nav-patterns
- Zona táctil de 48 dp y contraste 4,5:1: https://developer.android.com/guide/topics/ui/accessibility/apps
- Temas de Forui: https://forui.dev/docs/concepts/themes
- Campos de `FColors`: https://pub.dev/documentation/forui/latest/forui.theme/FColors-class.html
- Barra inferior de Forui: https://forui.dev/docs/widgets/navigation/bottom-navigation-bar
- Grupos de filas de Forui: https://forui.dev/docs/tile/tile-group
