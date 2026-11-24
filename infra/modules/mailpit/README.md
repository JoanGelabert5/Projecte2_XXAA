# Mòdul mailpit

Desplega el servei `mailpit` en Docker. Inclou la configuració del servei, els muntatges, els logs i la comprovació de salut quan la imatge ho permet.

El consumidor configura el provider Docker i proporciona una imatge accessible, xarxes existents i, quan correspon, un volum persistent existent. Aquest mòdul no crea ni elimina xarxes o volums: el seu cicle de vida és independent del contenidor. No depèn de carpetes `environments`, de scripts del projecte ni de cap altre mòdul. Les plantilles incloses es resolen amb `path.module`.

| Entrada | Tipus | Valor per defecte |
| --- | --- | --- |
| `name` | `string` | Obligatori |
| `environment` | `string` | Obligatori |
| `image` | `string` | Obligatori |
| `networks` | `list(string)` | Obligatori |
| `project` | `string` | `"practica2"` |
| `aliases` | `list(string)` | `["mailpit"]` |
| `restart` | `string` | `"no"` |
| `memory` | `number` | `96` |
| `log_options` | `map(string)` | `{"max-size": "10m", "max-file": "3", "mode": "non-blocking", "max-buffer-size": "4m"}` |
| `volume_name` | `string` | Obligatori |
| `host_port` | `number` | `8025` |
| `bind_address` | `string` | `"127.0.0.1"` |
| `max_messages` | `number` | `100` |

Les descripcions detallades de les entrades són a `variables.tf`. Outputs: `id` i `name`. Els secrets són sensibles per ocultar-los al pla, però Terraform els pot conservar a l'estat. No distribueixis l'estat ni les credencials.

Per reutilitzar-lo, copia aquest directori complet (incloses les plantilles), configura `kreuzwerker/docker` al teu mòdul arrel i declara `module "mailpit"` amb les entrades obligatòries. La instància d'exemple usada en aquesta pràctica és a `infra/environments/prod/` (ruta dins el repositori). Els valors per defecte són de laboratori i es poden sobreescriure.

Els blocs `moved` només migren recursos gestionats amb l'antiga adreça; no creen contenidors addicionals.
