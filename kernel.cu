#include "common/book.h"
#include "common/cpu_bitmap.h"
#include <stdio.h>

#define DIM 1024

struct Complex {
    float r, i;
    __device__ Complex(float a, float b) : r(a), i(b) {}
    __device__ float magnitude2() { return r * r + i * i; }
    __device__ Complex operator*(const Complex& a) {
        return Complex(r * a.r - i * a.i, i * a.r + r * a.i);
    }
    __device__ Complex operator+(const Complex& a) {
        return Complex(r + a.r, i + a.i);
    }
};



CPUBitmap* g_bitmap = nullptr;
unsigned char* dev_bitmap = nullptr;

float g_zoom = 1.0f, g_offsetX = 0.0f, g_offsetY = 0.0f;

__global__ void julia_kernel(unsigned char* ptr, float zoom, float offsetX, float offsetY) {
    int x = blockIdx.x;
    int y = blockIdx.y;
    int offset = (x + y * gridDim.x)*4;

    float jx = 1.5 * (x - DIM / 2 + offsetX) / (0.5 * zoom * DIM);
    float jy = (y - DIM / 2 + offsetY) / (0.5 * zoom * DIM);

    Complex c(-0.8, 0.156);
    Complex a(jx, jy);
    int i = 0;
    for (i = 0; i < 200; i++) {
        a = a * a + c;
        //узкое место?
        if (a.magnitude2() > 1000) break;
    }

    ptr[offset + 0] = i * 7;    // Red
    ptr[offset + 1] = i * 3;    // Green
    ptr[offset + 2] = i * 5;    // Blue
    ptr[offset + 3] = 255;      // Alpha
}

void update_fractal() {
    dim3 grid(DIM, DIM);
    julia_kernel <<<grid,1>>> (dev_bitmap, g_zoom, g_offsetX, g_offsetY);
    cudaMemcpy(g_bitmap->get_ptr(), dev_bitmap, g_bitmap->image_size(), cudaMemcpyDeviceToHost);
    glutPostRedisplay();
    printf("Zoom: %.2f, Offset: (%.0f, %.0f)\n", g_zoom, g_offsetX, g_offsetY);
}

void display() {
    glClear(GL_COLOR_BUFFER_BIT);
    glRasterPos2i(-1, -1);  
    glDrawPixels(g_bitmap->x, g_bitmap->y, GL_RGBA, GL_UNSIGNED_BYTE, g_bitmap->get_ptr());
    glutSwapBuffers();
}

void keyboard(unsigned char key, int x, int y) {
    switch (key) {
    case 27: exit(0); break;           // Esc
    case '=': case '+':  case ' ':    // Zoom in
        g_zoom *= 1.2f; update_fractal(); break;
    case '-': case '_':              // Zoom out  
        g_zoom /= 1.2f; update_fractal(); break;
    case 'r':                          // Reset
        g_zoom = 1.0f; g_offsetX = g_offsetY = 0.0f;update_fractal(); break;
    }
}

void specialKeys(int key, int x, int y) {
    switch (key) {
    case GLUT_KEY_UP:    g_offsetY += 20; update_fractal(); break;
    case GLUT_KEY_DOWN:  g_offsetY -= 20; update_fractal(); break;
    case GLUT_KEY_LEFT:  g_offsetX -= 20; update_fractal(); break;
    case GLUT_KEY_RIGHT: g_offsetX += 20; update_fractal(); break;
    }
}

int main(int argc, char** argv) {
    glutInit(&argc, argv);
    glutInitDisplayMode(GLUT_DOUBLE | GLUT_RGBA);
    glutInitWindowSize(DIM, DIM);
    glutCreateWindow("Interactive Julia Fractal");

    g_bitmap = new CPUBitmap(DIM, DIM);
    cudaMalloc((void**)&dev_bitmap, g_bitmap->image_size());

    printf("Controls:\n");
    printf("  ESC - Exit\n");
    printf("  +/- - Zoom in/out\n");
    printf("  Arrows - Move\n");
    printf("  R - Reset view\n");

    update_fractal();
    glutDisplayFunc(display);
    glutKeyboardFunc(keyboard);
    glutSpecialFunc(specialKeys);

    glutMainLoop();

    cudaFree(dev_bitmap);
    delete g_bitmap;

    return 0;
}