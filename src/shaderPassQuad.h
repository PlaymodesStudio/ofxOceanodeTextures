#pragma once

#include "ofAppRunner.h"
#include "ofGLProgrammableRenderer.h"
#include "ofGraphics.h"
#include "ofVboMesh.h"

class ShaderPassQuad {
public:
    void draw(float width, float height){
        const auto &renderer = ofGetCurrentRenderer();
        if(renderer->getType() != ofGLProgrammableRenderer::TYPE ||
           renderer->getFillMode() != OF_FILLED || renderer->getRectMode() != OF_RECTMODE_CORNER){
            ofDrawRectangle(0, 0, width, height);
            return;
        }

        // Keep the rectangle's vertex order and reuse its GPU buffer across frames.
        if(mesh.getNumVertices() == 0){
            mesh.setMode(OF_PRIMITIVE_TRIANGLE_FAN);
            mesh.setUsage(GL_STATIC_DRAW);
            mesh.addVertex({0, 0, 0});
            mesh.addVertex({width, 0, 0});
            mesh.addVertex({width, height, 0});
            mesh.addVertex({0, height, 0});
        }else if(width != meshWidth || height != meshHeight){
            mesh.setVertex(1, {width, 0, 0});
            mesh.setVertex(2, {width, height, 0});
            mesh.setVertex(3, {0, height, 0});
        }
        meshWidth = width;
        meshHeight = height;
        mesh.draw(OF_MESH_FILL);
    }

private:
    ofVboMesh mesh;
    float meshWidth = 0;
    float meshHeight = 0;
};
