# SonarQube for IDE (antigo SonarLint)

[Voltar](../SonarQubeConfiguracao.md)

## 1. Objetivo

Corrigir problemas enquanto desenvolve, inclusive em feature/bugfix, sem sobrescrever o painel oficial. É uma camada de feedback, não substitui o scanner, Quality Gate, cobertura ou evidência Mantis.

**Connected Mode** aproxima regras, exclusões e estados do servidor. Nem toda regra inscrita no servidor pode rodar localmente; números da IDE e painel podem divergir.

## 2. Preparar credencial

My Account > Security > Generate Tokens. Crie **User Token** pessoal, com prazo de expiração conforme política. Não use o token de projeto na IDE. Não compartilhe esse token: ele herda permissões de usuário. Informe somente no diálogo de conexão e confirme o endereço corporativo.

## 3. IntelliJ IDEA

1. Settings > Plugins > Marketplace > SonarQube for IDE > Install. Reinicie.
2. Settings > Tools > SonarQube for IDE > Connections > +.
3. Escolha SonarQube Server; informe URL corporativa.
4. Gere ou informe User Token.
5. Em Project Settings, habilite Bind project to SonarQube; escolha conexão e Project Key exata.
6. Abra um arquivo; Findings mostra alertas. Rule explica a regra; Analyze with SonarQube for IDE permite análise de escopo local.

## 4. Eclipse

1. Help > Eclipse Marketplace, procure SonarQube for IDE/SonarLint (nome depende da versão).
2. File > New > Other > SonarQube > New SonarQube Connection.
3. Escolha SonarQube Server e URL; informe User Token.
4. Dê nome à conexão, Finish; vincule os projetos do workspace à chave correta.
5. Em Window > Show View > Other > SonarQube, veja On-The-Fly, Report, Rule Description e Bindings.
6. Para outro projeto, abra Bindings > Bind Projects.

## 5. VS Code (alternativa)

Instale a extensão oficial SonarQube for IDE. Abra sua view, crie conexão SonarQube Server, autentique com User Token e vincule o workspace ao projeto; confira a aba Problems e os detalhes da regra. A versão da extensão e Node/JRE necessários dependem dos idiomas e editor. Consulte a documentação da versão instalada.

## 6. Open in IDE e configuração compartilhada

Se a análise do servidor já terminou, abra Issues > issue > Open in IDE, quando disponível, com projeto local aberto e plugin instalado. Confira servidor/chave e autorize conexão apenas se corresponder ao ambiente conhecido.

A opção de compartilhar configuração do binding pode gerar JSON em .sonarlint com endereço e chave. Verifique conteúdo antes de versionar; não deve conter tokens. Compartilhe somente quando o time usa a mesma chave oficial.

## 7. Fluxo diário

1. Abra branch de trabalho e valide mudanças pelo plugin.
2. Leia a descrição da regra; avalie falso positivo só com base técnica.
3. Corrija e escreva testes; preserve comportamento do legado.
4. Commit e MR/PR conforme projeto.
5. Após integração, rode scanner oficial na branch de desenvolvimento.
6. Confirme painel e evidência.

| IDE não mostra o issue | Verificação |
|---|---|
| Projeto desvinculado | Confirme conexão/chave e sincronize |
| Arquivo fora de escopo | Verifique linguagem, exclusões e configuração de projeto |
| Regra só de servidor | Confirme suporte local |
| Erro de conexão | VPN, certificado, token de usuário e permissões |
| Plugin incompatível com IDE antiga | Use versão suportada, sem impor atualização ao ambiente legado |

Referências: [Connected Mode IntelliJ](https://docs.sonarsource.com/sonarqube-for-intellij/connect-your-ide/setup), [SonarQube for Eclipse](https://docs.sonarsource.com/sonarqube-for-eclipse/), [SonarQube for VS Code](https://docs.sonarsource.com/sonarqube-for-vs-code/).
