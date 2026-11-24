# Mòdul alertmanager

Desplega el servei `alertmanager` en Docker. Inclou la configuració del servei, els muntatges, els logs i la comprovació de salut quan la imatge ho permet.

El consumidor configura el provider Docker i proporciona una imatge accessible, xarxes existents i, quan correspon, un volum persistent existent. Aquest mòdul no crea ni elimina xarxes o volums: el seu cicle de vida és independent del contenidor. No depèn de carpetes `environments`, de scripts del projecte ni de cap altre mòdul. Les plantilles incloses es resolen amb `path.module`.

| Entrada | Tipus | Valor per defecte |
| --- | --- | --- |
| `name` | `string` | Obligatori |
| `environment` | `string` | Obligatori |
| `image` | `string` | Obligatori |
| `networks` | `list(string)` | Obligatori |
| `project` | `string` | `"practica2"` |
| `aliases` | `list(string)` | `["alertmanager"]` |
| `restart` | `string` | `"no"` |
| `memory` | `number` | `96` |
| `log_options` | `map(string)` | `{"max-size": "10m", "max-file": "3", "mode": "non-blocking", "max-buffer-size": "4m"}` |
| `volume_name` | `string` | Obligatori |
| `host_port` | `number` | `9093` |
| `bind_address` | `string` | `"127.0.0.1"` |
| `alert_email` | `string` | Obligatori |
| `smtp_enabled` | `bool` | `false` |
| `smtp_username` | `string` | `""` |
| `smtp_password` (sensible) | `string` | Secret buit; configurar per activar SMTP |
| `smtp_smarthost` | `string` | `"smtp.gmail.com:587"` |
| `smtp_server_name` | `string` | `"smtp.gmail.com"` |
| `mailpit_target` | `string` | `"mailpit:1025"` |
| `local_from` | `string` | `"alertes@xxaa2.local"` |

Les descripcions detallades de les entrades són a `variables.tf`. Outputs: `id` i `name`. Els secrets són sensibles per ocultar-los al pla, però Terraform els pot conservar a l'estat. No distribueixis l'estat ni les credencials.

Per reutilitzar-lo, copia aquest directori complet (incloses les plantilles), configura `kreuzwerker/docker` al teu mòdul arrel i declara `module "alertmanager"` amb les entrades obligatòries. La instància d'exemple usada en aquesta pràctica és a `infra/environments/prod/` (ruta dins el repositori). Els valors per defecte són de laboratori i es poden sobreescriure.

Els blocs `moved` només migren recursos gestionats amb l'antiga adreça; no creen contenidors addicionals.
