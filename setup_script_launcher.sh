#!/bin/bash
## --------------------------------------------------------
##  Template: setup_script_launcher
##  Author:    Fabiano (Refatorado por Gemini)
##  DateTime:  2023.03.16
##  Comentário: Script para criar ambiente de desenvolvimento Python sobre ngnix no Docker
## --------------------------------------------------------

# ----------------------------------------------------------------------
# 1. FUNÇÕES DE INICIALIZAÇÃO E PREPARAÇÃO
# ----------------------------------------------------------------------

# Variável global
appscripts="scripts"

# Função para carregar configurações e libs
setup_environment() {
    # 'echo_color' só será chamado DEPOIS que a lib_bash.sh for carregada
    
    # Garante formato Unix para arquivos de configuração e libs
    # É bom garantir que dos2unix esteja instalado antes de usá-lo
    apt-get update -qq > /dev/null
    apt-get install -y dos2unix android-tools-adb -qq > /dev/null

    # Define a variável appscripts para garantir o caminho correto (exemplo)
    appscripts="./scripts" # Ajuste conforme necessário
    
    # Importando source de Configurações da aplicação (script.cfg)
    ls -l "$appscripts/script.cfg"
    dos2unix "$appscripts/script.cfg"
    source "$appscripts/script.cfg"
    
    # Importando source da Biblioteca de funções bash (lib_bash.sh)
    dos2unix "$appscripts/lib_bash.sh"
    source "$appscripts/lib_bash.sh"

    # Agora o echo_color funciona:
    echo_color $RED "Preparação: construindo scripts para execução da aplicação"
}

# ----------------------------------------------------------------------
# 2. FUNÇÕES DE CRIAÇÃO DE SCRIPTS DE CONTROLE (PUBLISH, START, STOP, CLEAR)
# ----------------------------------------------------------------------

# Cria script para publicar/subir o Docker Compose
create_publish_script() {
    echo_color $GREEN "Entrando na pasta: $PWD"
    cat <<EOF > publish_${app_name}.sh
show_docker_config
show_docker_commands_custons
docker-compose -f $app_name/$docker_compose_file up --build -d $params_containers
dashboard_docker
EOF
}

# Cria script para carregar as configurações (Load)
create_load_script() {
    cat <<EOF > load_${app_name}.sh
    dos2unix scripts/script.cfg
    dos2unix scripts/lib_bash.sh
    source scripts/script.cfg
    source scripts/lib_bash.sh
EOF
}

# Cria script para iniciar o Docker Compose
create_start_script() {
    cat <<EOF > start_${app_name}.sh
    source scripts/script.cfg
    source scripts/lib_bash.sh
    docker_compose_file="docker-compose.yml"
    # - Construir e subir os containeres
    docker-compose -f $app_name/$docker_compose_file up --build -d $params_containers
    # - Verificar se os serviços estão rodando
    docker-compose -f $app_name/$docker_compose_file ps
    show_docker_config
    show_docker_commands_custons
EOF
}

# Cria script para parar todos os containers
create_stop_all_script() {
    cat <<EOF > stop_all.sh
    docker stop \$(docker ps -q)
    docker ps
    echo "\nTodas Aplicações $app_name fechadas"
EOF
}

# Cria script para parar containers específicos
create_stop_app_script() {
    cat <<EOF > stop_${app_name}.sh
    docker stop ${app_name}_nginx
    docker stop ${app_name}_py-app
    docker ps
    echo "\nAplicação $app_name fechada"
EOF
}

# Cria script para limpeza de recursos Docker
create_clear_script() {
    cat <<EOF > clear_${app_name}.sh
    # - Remove contêineres parados (sem afetar volumes ou imagens)
    docker container prune -f
    # - Remove imagens dangling (sem tags), liberando espaço, sem afetar as imagens ativamente utilizadas
    docker image prune -f
    # - Remove volumes que não estão sendo utilizados por contêineres ativos
    docker volume prune -f
    #docker image prune -a # Remove todas as imagens não utilizadas
    # - Lista todos os contêineres ativos
    docker ps
EOF
}

# ----------------------------------------------------------------------
# 3. FUNÇÕES DE CRIAÇÃO DA ESTRUTURA E ARQUIVOS DE APLICAÇÃO
# ----------------------------------------------------------------------

# Cria a estrutura de diretórios base
create_directory_structure() {
    echo_color $RED "Passo 1: Criação da sub Estrutura de Diretórios da aplicação"
    mkdir -p $containerhost
    mkdir -p $app_dir_con/py-app/app/lib
    mkdir -p $backup_dir_py
    mkdir -p $containerhost_py
    chmod -R 777 $containerhost
    cd $app_dir_con
    echo_color $GREEN "Entrando na pasta: $PWD"
}

# Cria arquivos Python de utilidade e lógica (lib_func.py, etc.)
create_python_files() {
    echo_color $RED "Passo 2: Criar os arquivos Python"
    
    # Subestrutura Python
    mkdir -p py-app/app
    chmod -R 777 py-app
    echo_color $LIGHT_CYAN "PYTHON $PWD"
    
    # 2.1 lib/lib_func.py (Lógica e HTML de Index)
    cat <<EOF > py-app/app/lib/lib_func.py
import ssl
import mysql.connector
from mysql.connector import Error
from flask_cors import CORS    
from flask import Flask, jsonify,render_template,request, redirect, url_for  
import os
# ... (conteúdo da função index() e conectar_e_executar() e runFlaskport() omitido por brevidade) ...
$(cat <<EOSH
def index():
# lib/lib_func.py
    return """<!DOCTYPE html>
<html lang='pt-BR'>
<head>
    <meta charset='UTF-8'>
    <meta name='viewport' content='width=device-width, initial-scale=1.0'>
    <title>Menu de Análise</title>
    <style>
        body {font-family: 'Arial', sans-serif; background-color: #f4f4f4; color: #333; margin: 0; padding: 20px; line-height: 1.6; }
        h1 {color: #2c3e50; text-align: center; margin-bottom: 20px; }
        ul {list-style-type: none; padding: 0; max-width: 600px; margin: 0 auto; border-radius: 8px; box-shadow: 0 4px 10px rgba(0, 0, 0, 0.1); background-color: #ffffff; }
        li {border-bottom: 1px solid #ddd; }
        li:last-child {border-bottom: none; }
        a {display: block; padding: 15px; text-decoration: none; color: #2980b9; font-weight: bold; transition: background-color 0.3s, color 0.3s; }
        a:hover {background-color: #2980b9; color: #ffffff; }
        p {text-align: center; margin: 20px 0; }
        pre {background-color: #eeeeee; border: 1px solid #ddd; border-radius: 5px; padding: 15px; overflow: auto; max-width: 600px; margin: 20px auto; } 
        .upload-container {text-align: -webkit-center;}
    </style>
</head>
<body>
    <h1>Bem-vindo ao sistema de Análise</h1>
    <ul>
        <li>
        <div class="upload-container">
            <form action="/upload" method="post" enctype="multipart/form-data">
                <input type="file" name="file" accept=".docx" required>
                <button class="upload-button" type="submit">Upload de DOCX</button>
            </form>
        </div>
        </li>
        <li><a href='/analisar_curriculo'>Análise de Currículos</a></li>
        <li><a href='/recomendar'>Sistema de Recomendação * </a></li>
        <li><a href='/chatbot'>Chatbot *</a></li>
        <li><a href='/analisar_sentimento'>Análise de Sentimentos</a></li>
        <li><a href='/visualizar'>Visualização de Dados</a></li>
        <li><a href='/visualizar_pre'>Visualização de Dados Pre *</a></li>
        <li><a href='/conectar'>Testar Conexão</a></li>
        <li><a href='/index2'>Página 2</a></li>
    </ul>
    <p>Hello World Setup Python!</p>
    <p>Execute esses comandos no bash e teste a conexão:</p>
    <pre>
    docker exec --privileged -it ${app_name}_my-db bash
    docker logs ${app_name}_my-db
    mysql -u root -p$db_root_pass
    create database $db_namedatabase;
    CREATE USER '$db_user'@'%' IDENTIFIED BY '$db_pass';
    GRANT ALL PRIVILEGES ON seu_banco_de_dados.* TO '$db_user'@'%';
    GRANT ALL PRIVILEGES ON *.* TO '$db_user'@'%';
    SELECT user, host FROM mysql.user WHERE user = '$db_user';
    FLUSH PRIVILEGES;
    </pre>
    <ul>
    <li><a href='https://$name_host:$app_port_py' target='_blank'>(PYTHON)</a></li>
    <pre>
    Abra o VSCode e conecte ao HOST ou WSL como  
        hostname : $name_host
        usuario: $name_user
        pasta da aplicação: $app_dir_con"
        pasta cache: $backup_dir_py
        pasta compartilhada: $containerhost_py 
        pasta upload: $app_source/py-app/app/uploads
        ftp://$name_host user: $name_user (SFTP HOST) 
        ssh $name_user@$name_host -p 22 (SSH HOST)
        ssh $ftp_user_py@$name_host -p $app_port_ssh_py senha : $ftp_pass_py (SSH DOCkER PYTHON)
    </pre>
    <li><a href='http://$name_host:$app_port_java/hello-world/hello' target='_blank'>(JAVA)</a></li>
    <pre>
        ssh $ftp_user_py@$name_host -p $app_port_ssh_java senha : $ftp_pass_py (SSH DOCkER JAVA)
    </pre>
        <li><a href='http://$name_host/' target='_blank'>(PHP)</a></li>
        <li><a href='http://$name_host:$app_port_react/' target='_blank'>(REACT)</a></li>
        <li><a href='http://$name_host:$app_port_emu/' target='_blank'>(ANDROID)</a></li>
    <pre>    
        No Host:
            adb devices
            adb connect vmlinuxd:5555
            adb -s vmlinuxd:5555 shell
            adb -s vmlinuxd:5555 install suaapk.apk #Instando apks 
            adb -s vmlinuxd:5555 push /home/userlnx/MyApp/ /storage/emulated/0/AppProjects/MyApp # subindo fontes
        Usar RealVNC para conectar no Android
        VNC Server:$name_host:$app_port_emu/ (VNC ANDROID)         
    </pre>
    </ul>
</body>
</html>
"""
def conectar_e_executar():
    host= "vmlinuxd"
    usuario="$db_user"
    senha= "$db_pass"
    banco_de_dados="seu_banco_de_dados"

    """
    Conecta ao banco de dados MySQL, executa as consultas e imprime os resultados.
    Args:
        host (str): O endereço do host do MySQL.
        usuario (str): O nome de usuário do MySQL.
        senha (str): A senha do MySQL.
        banco_de_dados (str): O nome do banco de dados.
    """
    conexao = None  # Inicializa com None
    try:
        # Conecta ao banco de dados
        conexao = mysql.connector.connect(
            host=host,
            user=usuario,
            password=senha,
            database=banco_de_dados
        )
        if conexao.is_connected():
            db_Info = conexao.get_server_info()
            print("Conectado ao MySQL Server versão ", db_Info)
            cursor = conexao.cursor()
            # Consulta 1: SELECT user, host FROM mysql.user WHERE user = '$db_user';
            cursor.execute("SELECT user, host FROM mysql.user WHERE user = '$db_user'")
            resultados_usuarios = cursor.fetchall()
            print("\nResultados da consulta SELECT user, host FROM mysql.user WHERE user = '$db_user':")
            usuarios = []  #lista para armazenar os usuarios
            for linha in resultados_usuarios:
                print(f"User: {linha[0]}, Host: {linha[1]}")
                usuarios.append({"user": linha[0], "host": linha[1]}) #adicionando na lista
            # Consulta 2: SHOW GRANTS FOR '$db_user'@'%';
            cursor.execute("SHOW GRANTS FOR '$db_user'@'%'")
            resultados_permissoes = cursor.fetchall()
            print("\nResultados da consulta SHOW GRANTS FOR '$db_user'@'%':")
            permissoes = [] #lista para armazenar as permissoes
            for linha in resultados_permissoes:
                print(linha[0])  # Imprime a concessão (grant)
                permissoes.append(linha[0]) #adicionando na lista
            return jsonify({"status": "success",
                            "message": "Conexão e consultas bem-sucedidas",
                            "usuarios": usuarios,
                            "permissoes": permissoes})
        else:
            return jsonify({"status": "error", "message": "Falha ao conectar ao banco de dados."})
    except mysql.connector.Error as e:
        print("Erro ao conectar ao MySQL:", e)
        return jsonify({"status": "error", "message": str(e)})
    finally:
        # Fecha a conexão
        if conexao and conexao.is_connected():
            cursor.close()
            conexao.close()
            print("Conexão ao MySQL foi fechada")
        else:
            print("Nenhuma conexão para fechar.")
            # Decide o que retornar aqui se não houver conexão para fechar
            # Pode ser uma mensagem informativa ou um erro.
            return jsonify({"status": "info", "message": "Nenhuma conexão para fechar."})

    # Exemplo de uso: Substitua pelas suas credenciais reais
    #host = "localhost"  # Ou o endereço IP do seu host Docker, se não for localhost
    #usuario = "$db_user"  # Ou '$db_user', se você quiser usar esse usuário
    #senha = "$db_pass"
    vbanco_de_dados = "mysql"  # ou 'seu_banco_de_dados' se as grants foram criadas nesse banco
    #conectar_e_executar(host, usuario, senha, banco_de_dados)     
    #pip install mysql-connector-python
def runFlaskport(app, debug, host, port):
    # Caminho para o certificado SSL e a chave privada
    ssl_cert = 'ssl/nginx-ssl.crt'
    ssl_key = 'ssl/nginx-ssl.key'        
    # Configurações de contexto SSL
    ssl_context = ssl.SSLContext(ssl.PROTOCOL_TLS)
    ssl_context.load_cert_chain(ssl_cert, ssl_key)        
    app.run(ssl_context=ssl_context, debug=debug, host=host, port=port)    
EOSH
)
EOF

    # 2.2 curriculo_analisador.py
    cat <<EOF > py-app/app/curriculo_analisador.py         
# Instale com: pip install python-docx
from docx import Document
def extrair_curriculo(caminho_arquivo):
    #caminho_pdf ='uploads/Profile.pdf'
    caminho_word ='uploads/Profile.docx'
    #converter_pdf_para_word(caminho_pdf,caminho_word)
    doc = Document(caminho_word)
    texto = []
    for par in doc.paragraphs:
        texto.append(par.text)
    return texto
def converter_pdf_para_word(caminho_pdf, caminho_word):
    # Cria um objeto Converter
    cv = Converter(caminho_pdf)
    # Converte o PDF para Word
    cv.convert(caminho_word, start=0, end=None)
    cv.close()  # Fecha o conversor    
EOF
    
    # 2.3 sistema_recomendacao.py
    cat <<EOF > py-app/app/sistema_recomendacao.py         
# Instale com: pip install scikit-learn pandas
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity
# Exemplo de candidatos
dados = {
    "Candidato": ["Candidato 1", "Candidato 2"],
    "Habilidades": ["Python, Machine Learning", "Python, Data Science, SQL"]
}
df = pd.DataFrame(dados)
# Análise
def recomendar_candidato(vaga_habilidades):
    tfidf = TfidfVectorizer().fit_transform(df['Habilidades'])
    tfidf_vaga = tfidf.transform([vaga_habilidades])
    similaridade = cosine_similarity(tfidf_vaga, tfidf).flatten()
    return df.iloc[similaridade.argsort()[::-1]]
EOF
    
    # 2.4 chatbot.py
    cat <<EOF > py-app/app/chatbot.py              
# Instale com: pip install chatterbot chatterbot_corpus
from chatterbot import ChatBot
from chatterbot.trainers import ChatterBotCorpusTrainer
chatbot = ChatBot('Recrutador')
# Treinando o chatbot
trainer = ChatterBotCorpusTrainer(chatbot)
trainer.train("chatterbot.corpus.portuguese")
# Utilizando o chatbot
def chat():
    print("Candidato: (escreva 'sair' para sair)")
    while True:
        entrada = input("Você: ")
        if entrada.lower() == 'sair':
            break
        resposta = chatbot.get_response(entrada)
        print(f"Chatbot: {resposta}")
if __name__ == "__main__":
    chat()
EOF
    
    # 2.5 analise_sentimentos.py
    cat <<EOF > py-app/app/analise_sentimentos.py         
# Instale com: pip install textblob
from textblob import TextBlob
def avaliar_sentimento(texto):
    analise = TextBlob(texto)
    return analise.sentiment
EOF
    
    # 2.6 visualizacao.py
    cat <<EOF > py-app/app/visualizacao.py         
# Instale com: pip install matplotlib
import matplotlib.pyplot as plt
def view_dados():
    # Dados fictícios
    candidatos = ['Candidato 1', 'Candidato 2', 'Candidato 3']
    habilidades = [3, 5, 2]  # Número de habilidades    
    # Criar gráfico
    plt.bar(candidatos, habilidades)
    plt.ylabel('Número de Habilidades')
    plt.title('Comparação de Habilidades dos Candidatos')
    plt.show()    
    # Retornar os dados
    return list(zip(candidatos, habilidades))
EOF
    
    # 2.7 analise_pretreinado.py
    cat <<EOF > py-app/app/analise_pretreinado.py         
#pip install transformers torch
from transformers import pipeline
import requests
def usar_pipeline_local(texto_curriculo):
    try:
        # Inicializando o pipeline
        nlp = pipeline("ner", model="dbmdz/bert-large-cased-finetuned-conll03-english", aggregation_strategy="simple")
        resultado = nlp(texto_curriculo)
        return resultado
    except Exception as e:
        print(f"Ocorreu um erro ao analisar o currículo: {e}")
        return None
def usar_api_online(texto_curriculo, api_token):
    try:
        MODEL_NAME = "dbmdz/bert-large-cased-finetuned-conll03-english"
        headers = {
            "Authorization": f"Bearer {api_token}"
        }
        payload = {
            "inputs": texto_curriculo
        }
        # Fazendo a solicitação para a API
        response = requests.post(
            f"https://api.huggingface.co/models/{MODEL_NAME}",
            headers=headers,
            json=payload
        )
        # Obtendo a resposta
        if response.status_code == 200:
            return response.json()
        else:
            print(f"Erro ao acessar a API: {response.status_code} - {response.text}")
            return None
    except Exception as e:
        print(f"Ocorreu um erro ao usar a API online: {e}")
        return None
EOF

    # 2.8 app.py (Main Flask)
    cat <<EOF > py-app/app/app.py
#from pdf2docx import Converter
from curriculo_analisador import extrair_curriculo #Análise de Currículos
#from sistema_recomendacao import recomendar_candidato #Sistema de Recomendação
#from chatbot import iniciar_chat #Chatbot
from analise_sentimentos import avaliar_sentimento  #Análise de Sentimentos
from visualizacao import view_dados # Visualização de Dados
#from analise_pretreinado import analise_pre # Visualização de Dados Pre
from lib.lib_func import *
app = Flask(__name__)    
# Configura o CORS para permitir todas as origens e credenciais
CORS(app, supports_credentials=True)    
@app.route('/upload', methods=['GET', 'POST'])  # Rota para receber o upload
def recebepdf():
    # Configurando o diretório de upload
    UPLOAD_FOLDER = 'uploads'
    app.config['UPLOAD_FOLDER'] = UPLOAD_FOLDER
    # Certifique-se de que a pasta de uploads exista
    if not os.path.exists(UPLOAD_FOLDER):
        os.makedirs(UPLOAD_FOLDER)
    if request.method == 'POST':
        if 'file' not in request.files:
            return 'Nenhum arquivo foi enviado', 400        
        file = request.files['file']        
        if file.filename == '':
            return 'Nenhum arquivo selecionado', 400        
        if file and file.filename.endswith('.docx'):
            # Define o caminho completo para salvar o arquivo
            file_path = os.path.join(app.config['UPLOAD_FOLDER'], 'Profile.docx')
            file.save(file_path)  # Salva o arquivo
            return 'Arquivo salvo com sucesso!', 200
        else:
            return 'Formato de arquivo inválido. Apenas .docx é permitido', 400
@app.route('/') # MAIN
def idx():
    return index()
@app.route("/index2") #Página 2
def index2():
    return render_template("index.html")
@app.route("/conectar", methods=["GET", "POST"]) #Testar Conexão
def con_exe():
    return conectar_e_executar()
@app.route("/analisar_curriculo", methods=["GET"]) #Análise de Currículos
def rota_analisar_curriculo():
    texto= extrair_curriculo("caminhoarquivo")
    curriculo_data = {
        "curriculo": "\n".join(texto)  # Junta o texto em uma string
    }    
    # Retorna o dicionário como JSON
    return jsonify(curriculo_data)  
#@app.route("/recomendar", methods=["POST"]) #Sistema de Recomendação
#def rota_recomendar():
#    data = request.get_json()
#    #vaga = data.get("dados", {})
#    vaga = "Python, Machine Learning"
#    #print(recomendar_candidato(vaga))
#    resultado = recomendar_candidato(vaga)
#    return jsonify(resultado)
#@app.route("/chatbot", methods=["GET"]) #Chatbot
#def rota_chatbot():
#    data = request.get_json()
#    pergunta = data.get("pergunta", "")
#    resposta = responder_chatbot(pergunta)
#    return jsonify({"resposta": resposta})
@app.route("/analisar_sentimento", methods=["GET"]) #Análise de Sentimentos
def rota_analisar_sentimento():
    #data = request.get_json()
    #texto = data.get("texto", "")
    texto = "Estou muito animado com esta oportunidade!"
    resultado = avaliar_sentimento(texto)
    return jsonify(resultado)
@app.route("/visualizar", methods=["GET"]) #Visualização de Dados
def rota_visualizar():
    #data = request.get_json()
    #parametros = data.get("parametros", {})
    resultado = view_dados()
    return jsonify({"status": "View gerado", "data": resultado})    
#@app.route("/visualizar_pre", methods=["GET"]) #Visualização de Dados Pre
#def rota_visualizar_pre():
#    curriculo = "Seu texto de currículo aqui."  # Substitua por um texto de currículo real
#    # Perguntando ao usuário qual método prefere
#    escolha = input("Você prefere usar (1) O modelo local ou (2) A API online? (digite 1 ou 2): ")
#    if escolha == "1":
#        resultado = usar_pipeline_local(curriculo)
#        print("Resultado da análise com modelo local:")
#        print(resultado)
#    elif escolha == "2":
#        api_token = input("Por favor, insira seu token de acesso da Hugging Face: ")
#        resultado = usar_api_online(curriculo, api_token)
#        print("Resultado da análise com a API online:")
#        print(resultado)
#    else:
#        print("Escolha inválida. Por favor, digite 1 ou 2.")

if __name__ == '__main__':
    runFlaskport(app, True, '0.0.0.0', $app_port_py)
EOF
    
    # 2.9 requirements.txt
    echo_color $RED "Passo 3: Criar o arquivo requirements.txt"
    cat <<EOF > py-app/app/requirements.txt
# ------------------- Framework para a aplicação web --------------------------------------------
Flask==2.1.1
flask_cors==4.0.0
Werkzeug==2.1.1
# ------------------- Manipulação e análise de dados ------------------------------------------
numpy==1.21.2
#pandas==1.3.3
# ------------------- Modelos de machine learning ---------------------------------------------
#scikit-learn==0.24.2
# ------------------- Processamento de linguagem natural
#nltk==3.6.2
textblob==0.15.3
# ------------------- Visualização de dados ---------------------------------------------------
matplotlib==3.4.3
#seaborn==0.11.2
# ------------------- Visualização de dados pre ---------------------------------------------------
#torch==1.12.1
#transformers==4.20.1
# ------------------- Bibliotecas para criar chatbots -----------------------------------------
#ChatterBot==1.0.5
# Deep Learning (se necessário) -------------------------------------------
#tensorflow==2.6.0
# ------------------- Bibliotecas para manipulação de arquivos --------------------------------
#pdf2docx==0.5.4
python-docx >=0.8.11
#openpyxl==3.1.2
#Pillow==9.0.1
#PyPDF2==1.26.0 #3.17.1
#pytesseract==0.3.10
#PyQtWebEngine==5.15.6
# ------------------- Outras dependências conforme necessário ---------------------------------
#PyExecJS==1.5.1
#PyMuPDF>=1.19.6
#pywin32==304
EOF
}

# Cria arquivos do projeto Java
create_java_files() {
    echo_color $LIGHT_CYAN "JAVA $PWD"
    mkdir -p java-app/src/main/java/com/example
    mkdir -p java-app/src/main/webapp/WEB-INF
    chmod -R 777 java-app
    
    # pom.xml
    new_pom_content=$(cat << EOF
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <groupId>com.example</groupId>
    <artifactId>hello-world</artifactId>
    <version>1.0-SNAPSHOT</version>
    <packaging>war</packaging>
    <properties>
        <maven.compiler.source>11</maven.compiler.source>
        <maven.compiler.target>11</maven.compiler.target>
    </properties>
    <dependencies>
        <dependency>
            <groupId>javax.servlet</groupId>
            <artifactId>javax.servlet-api</artifactId>
            <version>4.0.1</version>
            <scope>provided</scope>  </dependency>
        <dependency>
            <groupId>com.fasterxml.jackson.core</groupId>
            <artifactId>jackson-databind</artifactId>
            <version>2.16.0</version>  </dependency>    
        <dependency>
            <groupId>mysql</groupId>
            <artifactId>mysql-connector-java</artifactId>
            <version>8.0.9-rc</version> </dependency>
        </dependencies>
    <build>
        <finalName>hello-world</finalName>  <plugins>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-war-plugin</artifactId>
                <version>3.3.2</version>  <configuration>
                    <failOnMissingWebXml>false</failOnMissingWebXml> </configuration>
            </plugin>
            <plugin>
                <groupId>org.apache.maven.plugins</groupId>
                <artifactId>maven-compiler-plugin</artifactId>
                <version>3.8.1</version>
                <configuration>
                    <source>11</source>
                    <target>11</target>
                </configuration>
            </plugin>
        </plugins>
    </build>
</project>
EOF)
    update_file_if_different "java-app/pom.xml" "$new_pom_content"

    # HelloWorldServlet.java
    cat <<EOF > java-app/src/main/java/com/example/HelloWorldServlet.java
package com.example;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.io.PrintWriter;
@WebServlet("/hello") // Crucial:  This maps the URL /hello to this servlet.
public class HelloWorldServlet extends HttpServlet {
    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        response.setContentType("text/html");
        PrintWriter out = response.getWriter();
        out.println("<html><body>");
        out.println("<h1>Olá, Mundo!</h1>");
        out.println("<p>Esta é uma aplicação WAR simples no Tomcat.</p>");
        out.println("Execute esses comandos no bash e teste a conexão:<br>");
        out.println("docker exec --privileged -it \${app_name}_db bash<br>");
        out.println("docker logs \${app_name}_db<br>");
        out.println("mysql -u root -p$db_root_pass<br>");
        out.println("create database $db_namedatabase;<br>");
        out.println("CREATE USER 'seu_usuario'@'%' IDENTIFIED BY 'seu_senha_root';<br>");
        out.println("GRANT ALL PRIVILEGES ON seu_banco_de_dados.* TO 'seu_usuario'@'%';<br>");
        out.println("SELECT user, host FROM mysql.user WHERE user = 'seu_usuario';<br>");
        out.println("FLUSH PRIVILEGES;<br>");
        out.println("<a href='conectar'>testar conexão</a>");
        out.println("</body></html>");
    }
}
EOF

    # ConectarServlet.java
    cat <<EOF > java-app/src/main/java/com/example/ConectarServlet.java
package com.example;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.io.PrintWriter;//-----------------------
import java.sql.*;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import com.fasterxml.jackson.databind.ObjectMapper;
@WebServlet("/conectar") // Servlet para /conectar
public class ConectarServlet extends HttpServlet { // Usando uma classe separada para /conectar
    // Variáveis para armazenar as informações do banco de dados
    private String host = "$name_host";
    private String usuario = "$db_user";
    private String senha = "$db_pass";
    private String bancoDeDados = "$db_namedatabase";
    private String porta = "$db_port_mysql";
    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        processarConexao(request, response);
    }
    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        processarConexao(request, response);
    }
    protected void processarConexao(HttpServletRequest request, HttpServletResponse response) throws ServletException, IOException {
        response.setContentType("application/json"); // Define o tipo de conteúdo como JSON
        response.setCharacterEncoding("UTF-8"); // Importante para caracteres especiais
        PrintWriter out = response.getWriter();
        ObjectMapper mapper = new ObjectMapper();
        Connection conexao = null;
        PreparedStatement consultaUsuarios = null;
        PreparedStatement consultaPermissoes = null;
        ResultSet resultadosUsuarios = null;
        ResultSet resultadosPermissoes = null;
        try {
            // Registrar o driver MySQL
            Class.forName("com.mysql.cj.jdbc.Driver");
            Map<String, Object> resposta = new HashMap<>();
            resposta.put("coneccao", "Conexão estabelecida com sucesso!");
            String jsonResposta = mapper.writeValueAsString(resposta);
            out.print(jsonResposta);
        } catch (ClassNotFoundException e) {
            Map<String, Object> resposta = new HashMap<>();
            resposta.put("coneccao", "O driver JDBC do MySQL não foi encontrado. Verifique se ele está no classpath.!");
            String jsonResposta = mapper.writeValueAsString(resposta);
            out.print(jsonResposta);
            e.printStackTrace();
        }
        try {
            // Conecta ao banco de dados
            conexao = DriverManager.getConnection("jdbc:mysql://" + host + ":" + porta + "/" + bancoDeDados + "?useSSL=false", usuario, senha);
            if (conexao != null) {
                // Consulta 1: SELECT user, host FROM mysql.user WHERE user = '$db_user';
                consultaUsuarios = conexao.prepareStatement("SELECT user, host FROM mysql.user WHERE user = '$db_user'");
                resultadosUsuarios = consultaUsuarios.executeQuery();
                List<Map<String, String>> usuarios = new ArrayList<>();
                while (resultadosUsuarios.next()) {
                    Map<String, String> usuarioMap = new HashMap<>();
                    usuarioMap.put("user", resultadosUsuarios.getString("user"));
                    usuarioMap.put("host", resultadosUsuarios.getString("host"));
                    usuarios.add(usuarioMap);
                }
                // Consulta 2: SHOW GRANTS FOR '$db_user'@'%';
                consultaPermissoes = conexao.prepareStatement("SHOW GRANTS FOR '$db_user'@'%'");
                resultadosPermissoes = consultaPermissoes.executeQuery();
                List<String> permissoes = new ArrayList<>();
                while (resultadosPermissoes.next()) {
                    permissoes.add(resultadosPermissoes.getString(1)); // O resultado é uma única coluna
                }
                // Criar um mapa para a resposta JSON
                Map<String, Object> resposta = new HashMap<>();
                resposta.put("status", "success");
                resposta.put("message", "Conexão e consultas bem-sucedidas");
                resposta.put("usuarios", usuarios);
                resposta.put("permissoes", permissoes);
                // Converter o mapa para JSON usando Jackson
                String jsonResposta = mapper.writeValueAsString(resposta);
                out.print(jsonResposta); // Enviar a resposta JSON
            } else {
                Map<String, String> resposta = new HashMap<>();
                resposta.put("status", "error");
                resposta.put("message", "Falha ao conectar ao banco de dados.");
                String jsonResposta = mapper.writeValueAsString(resposta);
                out.print(jsonResposta);
            }
        } catch (SQLException e) {
            Map<String, String> resposta = new HashMap<>();
            resposta.put("status", "error");
            resposta.put("message", "Erro ao conectar ao MySQL: " + e.getMessage()); // Pegar a mensagem do erro
            String jsonResposta = mapper.writeValueAsString(resposta);
            out.print(jsonResposta);
        } finally {
            // Fecha a conexão, PreparedStatement e ResultSet no bloco finally para garantir o fechamento
            try {
                if (resultadosUsuarios != null) {
                    resultadosUsuarios.close();
                }
                if (consultaUsuarios != null) {
                    consultaUsuarios.close();
                }
                if (resultadosPermissoes != null) {
                    resultadosPermissoes.close();
                }
                if (consultaPermissoes != null) {
                    consultaPermissoes.close();
                }
                if (conexao != null) {
                    conexao.close();
                    System.out.println("Conexão ao MySQL foi fechada");
                }
            } catch (SQLException se) {
                System.err.println("Erro ao fechar a conexão: " + se.getMessage());
            }
        }
    }
}
EOF

    # web.xml
    cat <<EOF > java-app/src/main/webapp/WEB-INF/web.xml
<?xml version="1.0" encoding="UTF-8"?>
<web-app xmlns="http://xmlns.jcp.org/xml/ns/javaee"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://xmlns.jcp.org/xml/ns/javaee http://xmlns.jcp.org/xml/ns/javaee/web-app_3_1.xsd"
         version="3.1">
</web-app>
EOF

    # .dockerignore
    cat <<EOF > java-app/_.dockerignore
target/
*.log
*.class
*.jar
EOF
}

# Cria arquivos do projeto React
create_react_files() {
    echo_color $LIGHT_CYAN "REACT $PWD"
    mkdir -p react-app/src
    
    # App.js
    cat <<EOF > react-app/src/App.js
// src/App.js
import React from 'react';
//import { BrowserRouter, Route, Routes } from 'react-router-dom';
function App() {
    return (
        //<BrowserRouter basename="/react/"> {/* Define o basename aqui */}
            <div>
                <h1>Hello, World!</h1>
            </div>
        //</BrowserRouter>
    );
}
export default App;
EOF
}

# Cria arquivos do projeto PHP
create_php_files() {
    echo_color $LIGHT_CYAN "PHP $PWD"
    mkdir -p php-app/src
    
    # nginx.conf (Para o Dockerfile PHP)
    cat <<EOF > php-app/nginx.conf
server {
    listen        $app_port_php;
    listen    [::]:$app_port_php;
    server_name $name_host;
    location / {
        root   /usr/share/nginx/html;
        index  index.html index.htm;
    }
    error_page    500 502 503 504  /50x.html;
    location = /50x.html {
        root   /usr/share/nginx/html;
    }
}
EOF
    
    # index.php
    cat <<EOF > php-app/src/index.php
    <?php echo 'Hello , PHP Dockerized Web App!'; phpinfo(); ?>
EOF
}

# ----------------------------------------------------------------------
# 4. FUNÇÕES DE CRIAÇÃO DOS ARQUIVOS DOCKER
# ----------------------------------------------------------------------

# Cria Dockerfiles para os serviços
create_dockerfiles() {
    echo_color $RED "Passo 4: Criar Dockerfiles"
    
    # Dockerfile MySQL (my-db)
    mkdir -p my-db/docker-entrypoint-initdb.d
    cat <<EOF > my-db/docker-entrypoint-initdb.d/init.sql
    -- Cria o banco de dados (se não existir)
    CREATE DATABASE IF NOT EXISTS $db_namedatabase;
    -- Cria o usuário (se não existir) e dá permissões ao banco de dados
    CREATE USER IF NOT EXISTS '$db_user'@'%' IDENTIFIED BY '$db_pass';
    GRANT ALL PRIVILEGES ON $db_namedatabase.* TO '$db_user'@'%';
    -- Aplica as mudanças
    FLUSH PRIVILEGES;
EOF
    mkdir -p my-db/tmp
    cat <<EOF > my-db/tmp/my.cnf
[mysqld]
bind-address = 0.0.0.0
max_connections = 200
EOF
    cat <<EOF > my-db/Dockerfile
    FROM ${IMAGE_NAME_db_stage1}
    COPY ./tmp/my.cnf /etc/mysql/conf.d/my.cnf      
    EXPOSE $db_port_mysql
    CMD ["mysqld"]
EOF

    # Dockerfile Java (java-app)
    cat <<EOF > java-app/Dockerfile
# Use uma imagem de build do Maven (multi-stage builds)
FROM ${IMAGE_NAME_java_stage1} AS build
# Defina o diretório de trabalho no container
WORKDIR /app
# Copie apenas o pom.xml
COPY pom.xml .
# Baixe as dependências do Maven
RUN mvn dependency:go-offline
# Agora copie o código fonte
COPY src ./src
# Construa o projeto Maven
RUN mvn clean package -DskipTests
# Use a imagem do Tomcat
FROM ${IMAGE_NAME_java_stage2}
# Copie o arquivo WAR do container de build para o Tomcat
COPY --from=build /app/target/hello-world.war /usr/local/tomcat/webapps/hello-world.war
# Baixe o conector MySQL
RUN wget https://repo1.maven.org/maven2/mysql/mysql-connector-java/8.0.9-rc/mysql-connector-java-8.0.9-rc-sources.jar -O /usr/local/tomcat/lib/mysql-connector-java.jar
EOF

    # Dockerfile Python (py-app)
    cat <<EOF > py-app/Dockerfile
    #>- Usar a imagem base Python <br>
    FROM ${IMAGE_NAME_py_stage1}
    # Variáveis de ambiente
    ENV DEBIAN_FRONTEND=noninteractive
    # Atualize o pip
    RUN pip install --upgrade pip
    # Atualizar e instalar pacotes necessários (SSH, FTP, libs Python)
    RUN apt-get update && apt-get install -y \
        openssh-server \
        vsftpd \
        && rm -rf /var/lib/apt/lists/*
    RUN apt-get update && apt-get install -y python3 python3-pip
    RUN pip3 install mysql-connector-python
    # Adiciona e configura usuário FTP/SSH
    RUN useradd -m $ftp_user_py && mkdir /var/run/sshd && echo "$ftp_user_py:$ftp_pass_py" | chpasswd
    RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config
    RUN echo "root:$ftp_pass_py" | chpasswd
    # Cria diretório /app e define permissões
    RUN mkdir -p /app && chown root:$ftp_user_py /app && chmod 770 /app
    # Configurar o FTP
    RUN echo "write_enable=YES" >> /etc/vsftpd.conf && \
        echo "local_root=/app" >> /etc/vsftpd.conf && \
        echo "userlist_enable=YES" >> /etc/vsftpd.conf && \
        echo "$ftp_user_py" >> /etc/vsftpd.userlist
    # Configurar o diretório home do usuário FTP
    RUN mkdir -p /home/$ftp_user_py && chown $ftp_user_py:$ftp_user_py /home/$ftp_user_py
    # Definir o diretório de trabalho no contêiner
    WORKDIR /app
    # Copiar o arquivo requirements.txt
    COPY app/requirements.txt .
    # Instalar as dependências do Python
    RUN pip install --timeout=120 -r requirements.txt
    # Copiar os arquivos da aplicação
    COPY app /app
    # Expor as portas do SSH, FTP e da aplicação Flask
    EXPOSE 22 21 $app_port_py
    # Iniciar o SSH, o FTP e a aplicação Flask
    CMD service ssh start && service vsftpd start && python app.py
EOF

    # Dockerfile React (react-app)
    cat <<EOF > react-app/Dockerfile
    # Use uma imagem base do Node.js
    FROM ${IMAGE_NAME_react_stage1} as build
    # Define o diretório de trabalho
    WORKDIR /app    
    # Instala o create-react-app globalmente
    RUN npm install -g create-react-app    
    # Cria um novo aplicativo React
    RUN npx create-react-app react-app    
    # Define o diretório de trabalho no aplicativo criado
    WORKDIR /app/react-app    
    # Constrói o aplicativo
    RUN npm run build          
    # Usar a imagem do Nginx para servir a aplicação    
    FROM ${IMAGE_NAME_react_stage2}
    # Copia os arquivos de build para o diretório do Nginx
    COPY --from=build /app/react-app/build /usr/share/nginx/html    
    # Expõe a porta na qual a aplicação servida ficará disponível
    EXPOSE $app_port_react    
    # Comando para iniciar o Nginx
    CMD ["nginx", "-g", "daemon off;"]
EOF

    # Dockerfile Android Emulator (adr-app/Dockerfile.emu)
    mkdir -p adr-app
    cat <<EOF > adr-app/Dockerfile.emu
    # Dockerfile
    FROM ${IMAGE_NAME_emu_stage1}
    EXPOSE 6080 5554 5555
    CMD ["bash"]
EOF
    
    # Dockerfile Android (adr-app/Dockerfile)
    cat <<EOF > adr-app/Dockerfile
    FROM ${IMAGE_NAME_adr_stage1}      
EOF
    
    # Dockerfile PHP (php-app)
    cat <<EOF > php-app/Dockerfile
FROM php:8.0-fpm
COPY src/ /var/www/html
WORKDIR /var/www/html
# Ajusta as permissões: atribui propriedade ao usuário www-data e define permissões
RUN chown -R www-data:www-data /var/www/html && \
    chmod -R 755 /var/www/html
EXPOSE $app_port_php
CMD ["php-fpm"]
EOF
}

# Cria o arquivo de configuração do Nginx (nginx.conf)
create_nginx_conf() {
    echo_color $RED "Passo 5: Criar o arquivo de configuraço do Nginx com ssl(nginx.conf)"
    echo_color $LIGHT_CYAN "NGINX $PWD"
    #-------------------------------------------------------------------------------------
    cat <<EOF > $nginx_conf
user  nginx;
worker_processes  1;
error_log  /var/log/nginx/error.log warn;
pid    /var/run/nginx.pid;
events {
    worker_connections  1024;
}
http {
    include        /etc/nginx/mime.types;
    default_type  application/octet-stream;
    log_format  main  '\$remote_addr - \$remote_user [\$time_local] "\$request" '
                      '\$status \$body_bytes_sent "\$http_referer" '
                      '"\$http_user_agent" "\$http_x_forwarded_for"';
    access_log  /var/log/nginx/access.log  main;
    sendfile      on;
    keepalive_timeout  65;
    # Aplicação PHP (sem SSL, default na porta 80)
    server {
        listen 80;
        server_name vmlinuxd;
        root /var/www/html;
        index index.php index.html index.htm;
        location / {
            try_files \$uri \$uri/ =404;
        }
        # Configuração para processar arquivos PHP
        location ~ \.php\$ {
            include fastcgi_params;
            fastcgi_pass php-app:${app_port_php};
            fastcgi_index index.php;
            fastcgi_param SCRIPT_FILENAME /var/www/html\$fastcgi_script_name;
        }
    }
    # ... (Blocos de servidores comentados omitidos por brevidade) ...
}
EOF
}

# Cria o arquivo docker-compose.yml
create_docker_compose() {
    echo_color $RED "Passo 6: Criar o arquivo docker-compose.yml"
    echo_color $LIGHT_CYAN "COMPOSE $PWD"
    cat <<EOF > $docker_compose_file
    version: '3'
    services:
      py-app:
        build:  
            context: ./py-app
        container_name: ${app_name}_py-app
        ports:
          - "$app_port_py:$app_port_py"
          - "$app_port_ftp_py:21"
          - "$app_port_ssh_py:22"
        environment:
          - FTP_USER=${ftp_user_py}
          - FTP_PASS=${ftp_pass_py}
        volumes:
          - ${cur_dir}/${containerhost_py}:/${containerfolder_py}:rw
      nginx:
        image: nginx:latest
        container_name: ${app_name}_nginx
        ports:
          - "80:80"
          - "443:443"
        volumes:
          - ./nginx.conf:/etc/nginx/nginx.conf
          - ./php-app/src:/var/www/html
        depends_on:
          - php-app
      my-db:
        build:
          context: ./my-db
        container_name: ${app_name}_my-db
        restart: always
        environment:
          MYSQL_ROOT_PASSWORD: $db_root_pass
          MYSQL_DATABASE: $db_namedatabase
          MYSQL_USER: $db_user
          MYSQL_PASSWORD: $db_pass
        ports:
          - "$db_port_mysql:$db_port_mysql"
        volumes:
          - db_data:/var/lib/mysql
        healthcheck:
          test: ["CMD", "mysqladmin", "ping", "-h", "localhost", "-u", "root", "-p\${MYSQL_ROOT_PASSWORD}"]
          timeout: 20s
          retries: 3
        networks:
          - public_network
      java-app:
        build:
          context: ./java-app
        container_name: ${app_name}_java-app
        ports:
          - "$app_port_java:$app_port_java"
          - "$app_port_ssh_java:22"
        volumes:
          - ~/.m2:/root/.m2
      react-app:
        build:
          context: ./react-app
        container_name: ${app_name}_react-app
        ports:
          - "$app_port_react:80"
      php-app:
        build:
          context: ./php-app
        container_name: ${app_name}_php-app
        volumes:
          - ./php-app/src:/var/www/html
        ports:
          - "$app_port_php:$app_port_php"
      android-emu:
        build:
          context: ./adr-app
          dockerfile: Dockerfile.emu
        container_name: ${app_name}_android-emu
        privileged: true
        ports:
          - "$app_port_adr:$app_port_adr"
          - "5554:5554"
          - "5555:5555"
          - "5900:5900"
        environment:
          - DEVICE=Samsung Galaxy Tab
          - API_LEVEL=30
          - TARGET=android-x86
        restart: always
        volumes:
          - ./adr-app:/storage/emulated:rw
    volumes:
        db_data:
    networks:
        public_network:
          driver: bridge
EOF
}

# ----------------------------------------------------------------------
# 5. FUNÇÕES DE EXECUÇÃO FINAL
# ----------------------------------------------------------------------

# Realiza a cópia de arquivos e geração de SSL
execute_final_pre_docker_steps() {
    echo_color $LIGHT_CYAN "BASH $PWD"
    
    # Cria diretórios de destino e copia arquivos de fonte
    mkdir -p $app_source/py-app/app/ssl
    mkdir -p $app_source/py-app/app/uploads
    mkdir -p $app_source/java-app/src
    mkdir -p $app_source/my-db
    mkdir -p $app_source/react-app/src
    mkdir -p $app_source/php-app/src
    mkdir -p $app_source/adr-app
    echo_color $GREEN "copiando arquivos de $app_source para $PWD"
    cp -r "$app_source"/* .
    chmod -R 777 "$app_source"
    chmod -R 777 $backup_dir_py

    # Passo 7: Gerar um certificado SSL autoassinado
    echo_color $RED "Passo 7: Gerar um certificado SSL autoassinado (opcional)"
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 -keyout py-app/app/ssl/nginx-ssl.key -out py-app/app/ssl/nginx-ssl.crt -subj "/CN=$name_host"
}

# Instala Docker e sobe os serviços
launch_docker_services() {
    echo_color $RED "Passo 8: Criando pasta da aplicação e Verificar e instalar Docker e Docker Compose"
    
    # Verificar e instalar Docker e Docker Compose (funções externas)
    install_docker_if_missing
    install_docker_compose_if_missing
    
    # Restaura imagens de backup, se houver
    vrf_dialog "carregar imagens de backup de $params_containers em $backup_dir_py?" ls
    restore_img_docker
    
    # Passo 9: Construir e subir os containeres
    echo_color $RED "Passo 9: Construir e subir os containeres"
    remove_and_recreate_docker_network "public_network"
    echo_color $RED "docker-compose -f $docker_compose_file up --build -d $params_containers"
    docker-compose -f $docker_compose_file up --build -d $params_containers

    # Passo 10: Verificar se os serviços estão rodando
    echo_color $RED "Passo 10: Verificar se os serviços estão rodando"
    docker-compose -f $docker_compose_file ps
}

# Finaliza e exibe o dashboard
finalize_and_cleanup() {
    echo_color $RED "Limpeza e Finalização"
    
    # Executa o script de limpeza (externo)
    . ../clear_"$app_name".sh

    # Exibe informações finais
    show_docker_config
    show_docker_commands_custons
    
    # Volta para o diretório inicial
    cd $cur_dir
    echo_color $GREEN "Entrando na pasta: $PWD"

    # Exibe Dashboard (função externa)
    dashboard_docker
    echo -e "\a"
}

# Função auxiliar para restaurar Imagens Docker (ESBOÇO, requer funções 'vrf_dialog' e 'restore_img_docker' na lib)
restore_docker_images_prompt() {
    echo_color $RED "Verificando se há backup de imagens Docker para restauração."
    # Assumindo que $params_containers está definido no script.cfg
    vrf_dialog "Carregar imagens de backup de $params_containers em $backup_dir_py?" ls
    # Se o usuário confirmou, a função restore_img_docker deve ser chamada
    restore_img_docker 
}

# Função principal que gerencia todos os caches locais
handle_local_caches() {
    echo_color $RED "Passo 0: Gerenciamento de Caches e Imagens Locais"
    
    # 1. Gerencia pacotes APT e PIP
    restore_apt_pip_caches

    # 2. Gerencia Imagens Docker
    restore_docker_images_prompt
}

# ----------------------------------------------------------------------
# 6. FUNÇÃO MAIN DE EXECUÇÃO
# ----------------------------------------------------------------------

main() {
    # 1. Inicializa o ambiente (carrega libs e configs)
    setup_environment

    # NOVO: Gerencia a restauração de caches e imagens (ANTES de criar e construir)
    #handle_local_caches

    # 2. Criação de Scripts de Controle (Substitua as funções pelos seus nomes reais)
    create_publish_script
    create_load_script
    create_start_script
    create_stop_all_script
    create_stop_app_script
    create_clear_script

    # 3. Criação da Estrutura e Arquivos de Aplicação
    create_directory_structure

    # 4. Geração dos arquivos de código das aplicações
    create_python_files
    create_java_files
    create_react_files
    create_php_files

    # 5. Geração dos arquivos Docker
    create_dockerfiles
    create_nginx_conf
    create_docker_compose
    
    # 6. Passos Finais antes de rodar o Docker
    execute_final_pre_docker_steps

    # 7. Lança os serviços Docker
    launch_docker_services

    # 8. Limpa e Finaliza
    finalize_and_cleanup
}

# Inicia a execução
main

#################################  BRAINSTORM  ###############################

#https://readme.so/pt/editor
#https://start.spring.io/
#https://profile-readme-generator.com/result
#https://dashboard.render.com/ 
#https://console.neon.tech/
#https://github.com/sickcodes/dock-droid?tab=readme-ov-file
#https://www.youtube.com/watch?v=QfmSEzRXN1o Anaconda Python e Jupyter Notebook