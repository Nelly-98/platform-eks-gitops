pipeline {
  agent {
    kubernetes {
      // Le pod qui exécute le build : créé au début, détruit à la fin
      yaml '''
apiVersion: v1
kind: Pod
spec:
  containers:
    - name: python
      image: python:3.12-slim
      command: ["sleep"]
      args: ["infinity"]
      resources:
        requests: { cpu: 200m, memory: 256Mi }
        limits: { memory: 512Mi }
'''
      defaultContainer 'python'
    }
  }
  stages {
    stage('Infos') {
      steps {
        sh 'python --version && echo "Agent : $(hostname)"'
      }
    }
    stage('Tests') {
      steps {
        dir('app/orders') {
          sh 'pip install -q -r requirements.txt pytest httpx'
          sh 'python -m pytest -q --junitxml=report.xml'
        }
      }
      post {
        always { junit 'app/orders/report.xml' }
      }
    }
  }
}