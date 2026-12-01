# Proteção de dados (LGPD) no Emprega Já

## O que já está no site (versão de teste)

- **Consentimento explícito** para criar perfil, oferecer serviço e anunciar vaga, com data e versão da política guardadas.
- **Minimização**: só nome, cidade, áreas e experiência são obrigatórios. Telefone, e-mail e bairro são opcionais. Não pedimos CPF nem documentos.
- **Contato protegido por padrão**: telefone e e-mail só vão para a empresa se a pessoa marcar a opção. O bairro nunca é mostrado.
- **Dados mascarados** na tela "Meus dados": `(91) 9••••-••21`, `ma•••@email.com`.
- **Direitos do titular (art. 18)**: ver, corrigir, copiar (portabilidade) e apagar todos os dados em "Meu perfil".
- **Alerta no chat** quando a pessoa tenta mandar telefone, e-mail ou endereço.
- **Sem rastreamento**: nada de anúncios, cookies de terceiros ou análise de visitas. Aviso na primeira visita.
- **Criptografia no aparelho**: perfil (inclusive foto e cartas de recomendação), perfil da empresa (logo e fotos do local), candidaturas, conversas, serviços e vagas publicadas são gravados cifrados com AES-GCM de 256 bits. A chave é gerada no próprio navegador, não pode ser exportada e fica no IndexedDB.
- Nesta versão, tudo fica **só no navegador** da pessoa. Nada vai para servidor.

## O que o servidor precisa ter quando o site tiver banco de dados

1. **Criptografia**: HTTPS em tudo; telefone, e-mail e endereço gravados cifrados no banco (por coluna), com chaves fora do banco.
2. **Acesso por dono**: cada pessoa só lê e altera os próprios dados (ex.: Row Level Security no Postgres/Supabase). A empresa só recebe o contato depois do consentimento daquela candidatura.
3. **Senhas** com hash forte (bcrypt ou argon2) e login com limite de tentativas.
4. **Registro de acesso**: guardar quem consultou dados de contato e quando.
5. **Prazo de guarda**: apagar ou anonimizar contas inativas (sugestão: 24 meses) e candidaturas de vagas encerradas.
6. **Exclusão real**: "Apagar meus dados" remove do banco e dos backups no ciclo seguinte.
7. **Encarregado (DPO)**: nome e contato publicados na política de privacidade.
8. **Incidentes**: plano para avisar a ANPD e as pessoas afetadas dentro do prazo da regulamentação vigente.
9. **Termos para contratantes**: uso dos dados só para a vaga anunciada e proibição de cobrar candidatos.
