// Pipeline standard pour une application Python.
// Utilisation dans un Jenkinsfile :
//   @Library('platform-lib') _
//   pythonPipeline(appDir: 'app/orders')
def call(Map cfg = [:]) {
    def appDir      = cfg.appDir ?: error('Le paramètre appDir est obligatoire')
    def pythonImage = cfg.pythonImage ?: 'python:3.12-slim'

    pipeline {
        agent {
            kubernetes {
                yaml libraryResource('podTemplates/python.yaml').replace('PYTHON_IMAGE', pythonImage)
                defaultContainer 'python'
            }
        }
        options {
            timeout(time: 20, unit: 'MINUTES')
            buildDiscarder(logRotator(numToKeepStr: '10'))
        }
        stages {
            stage('Tests') {
                steps {
                    dir(appDir) {
                        sh 'pip install -q --root-user-action=ignore -r requirements.txt pytest httpx'
                        sh 'python -m pytest -q --junitxml=report.xml'
                    }
                }
                post {
                    always { junit "${appDir}/report.xml" }
                }
            }
            stage('Build & Push') {
                when { expression { cfg.image } }    // seulement si une image est demandée
                steps {
                    script {
                        env.IMAGE_TAG = env.GIT_COMMIT.take(7)   // le tag = le commit court
                    }
                    container('kaniko') {
                        sh """
                        /kaniko/executor \
                            --context=\$(pwd)/${appDir} \
                            --dockerfile=\$(pwd)/${appDir}/Dockerfile \
                            --destination=${cfg.image}:${env.IMAGE_TAG}
                        """
                    }
                    echo "Image publiée : ${cfg.image}:${env.IMAGE_TAG}"
                }
            }
        }
    }
}