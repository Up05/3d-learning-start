package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import "core:math/linalg"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

Vector :: [3] f32

DynamicMeshData :: struct {
    vertex    : Vector,
    texcoords : [2] f32,
    normal    : Vector,
}
DynamicMesh :: struct {
    triangles : int,
    vertices  : int,
    points    : #soa [dynamic] DynamicMeshData,
    indices   : [dynamic] i16,
}

main :: proc() {

    rl.SetConfigFlags({ .WINDOW_RESIZABLE })
    rl.InitWindow(1280, 720, "3D demo")
    rl.SetTargetFPS(60)

    camera: rl.Camera3D = { 
        position = { 2, 1, 5 },
        target   = { 0, -1.5, 0 },
        up = { 0, 1, 0 },
        fovy = 45,
        projection = rl.CameraProjection.PERSPECTIVE
    }
    
    model := make_default_model(mesh_count = 20)

    for i in 0..<20 {
        y := (f32(i) + 1) * -1
        mesh := rl.GenMeshCube(y * -1, 1, y * -1)
        for j in 0..<int(mesh.vertexCount) {
            mesh.vertices[j*3 + 1] += y
        }
        rl.UpdateMeshBuffer(mesh, 0, mesh.vertices, size_of(f32) * mesh.vertexCount * 3, 0)
        model_set_mesh(&model, i, mesh)
    }

    shader := rl.LoadShaderFromMemory(#load("lights.vert"), #load("lights.frag"))
    if !rl.IsShaderValid(shader) {
        fmt.println("<shader invalid>")
        return
    }

    model.materials[0].shader = shader

    ssao := rl.LoadShaderFromMemory(#load("lights.vert"), #load("ssao.frag"))
    if !rl.IsShaderValid(shader) {
        fmt.println("<shader invalid>")
        return
    }
    ssao_samples := rl.GetShaderLocation(ssao, "samples")

    kernel := make_SSAO_sample_kernel()
    rl.SetShaderValueV(ssao, ssao_samples, raw_data(&kernel), .VEC3, len(kernel))

    ssao_depth  := rl.GetShaderLocation(ssao, "depth")
    ssao_noise  := rl.GetShaderLocation(ssao, "noise")
    ssao_window := rl.GetShaderLocation(ssao, "window")
    ssao_camera := rl.GetShaderLocation(ssao, "camera")

    rl.SetShaderValueTexture(ssao, ssao_noise, make_SSAO_noise())

    target := make_depth_buffer_rtex(rl.GetScreenWidth(), rl.GetScreenHeight())

    rl.HideCursor()
    rl.DisableCursor()
    for !rl.WindowShouldClose() {
        window := Vector { f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight()), 0 }

        if rl.IsWindowResized() {
            rl.UnloadTexture(target.texture)
            rl.UnloadTexture(target.depth)
            rlgl.UnloadFramebuffer(target.id)
            target = make_depth_buffer_rtex(rl.GetScreenWidth(), rl.GetScreenHeight())
        }
        
        rl.UpdateCamera(&camera, .FIRST_PERSON)

        rl.BeginTextureMode(target)
            rl.ClearBackground(rl.BLACK)
            rl.BeginMode3D(camera) 
                rl.DrawModel(model, {}, 1, rl. WHITE)
                // rl.DrawModelWires(model, {}, 1, rl. WHITE)
                rl.DrawGrid(40, 1)

            rl.EndMode3D()
        rl.EndTextureMode()
        
        rl.BeginDrawing()
            rl.ClearBackground(rl.BLACK)

            rl.BeginShaderMode(ssao)
                rl.SetShaderValueTexture(ssao, ssao_depth, target.depth)
                rl.SetShaderValue(ssao, ssao_window, &window, .VEC2)
                rl.SetShaderValue(ssao, ssao_camera, &camera.position, .VEC3)
                rl.DrawTexture(target.texture, 0, 0, rl.WHITE)
            rl.EndShaderMode()    

        rl.EndDrawing()



        // if rand.float32() < 0.1 do kernel = make_SSAO_sample_kernel()
    }


}

make_depth_buffer_rtex :: proc(width, height: i32) -> rl.RenderTexture2D {
    target: rl.RenderTexture2D
    target.id = rlgl.LoadFramebuffer()
    assert(target.id > 0)
    
    rlgl.EnableFramebuffer(target.id)

    target.texture.id      = rlgl.LoadTexture(nil, width, height, auto_cast rl.PixelFormat.UNCOMPRESSED_R8G8B8A8, 1);
    target.texture.width   = width;
    target.texture.height  = height;
    target.texture.format  = rl.PixelFormat.UNCOMPRESSED_R8G8B8A8;
    target.texture.mipmaps = 1;

    target.depth.id      = rlgl.LoadTextureDepth(width, height, false);
    target.depth.width   = width;
    target.depth.height  = height;
    target.depth.format  = auto_cast 19;       // DEPTH_COMPONENT_24BIT: Not defined in raylib
    target.depth.mipmaps = 1;

    rlgl.FramebufferAttach(target.id, target.texture.id, 0, 100, 0);
    rlgl.FramebufferAttach(target.id, target.depth.id, 100, 100, 0);

    fmt.assertf(rlgl.FramebufferComplete(target.id), "FBO: [ID %i] Framebuffer object created successfully", target.id)

    rlgl.DisableFramebuffer();

    return target
}

// screen-space ambient occlusion's hemisphere sample kernel
make_SSAO_sample_kernel :: proc() -> [64] Vector {
    r :: proc() -> f32 { return math.abs(rand.float32()) }

    kernel : [64] Vector
    for &v, i in kernel {
        v = { r(), r(), r() } * { 2, 2, 1 } - { 1, 1, 0 }
        v = linalg.normalize(v) 
        
        scale := f32(i) / 64
        v *= r() * linalg.lerp(f32(0.1), 1.0, scale * scale)
    }

    return kernel
}

make_SSAO_noise :: proc() -> rl.Texture {
    
    data: [16] [3] u8
    for i in 0..<16 {
        data[i] = {
            u8(rand.uint32() % 256),
            u8(rand.uint32() % 256),
            0
        }
    }
    
    fmt.println(data)
    texture: rl.Texture
    texture.id      = rlgl.LoadTexture(&data, 4, 4, auto_cast rl.PixelFormat.UNCOMPRESSED_R8G8B8, 1)
    texture.width   = 4
    texture.height  = 4
    texture.mipmaps = 1
    texture.format  = .UNCOMPRESSED_R8G8B8
    rl.SetTextureWrap(texture, .REPEAT)

    return texture

}

model_set_mesh :: proc(model: ^rl.Model, index: int, mesh: rl.Mesh, material_index := 0) {
    if i32(index) >= model.meshCount {
        panic("TODO maybe add dynamic resizing?")
    }

    model.meshes[index] = mesh
    model.meshMaterial[index] = i32(material_index)
}

make_default_model :: proc(mesh_count := 1) -> rl.Model {
    model: rl.Model
    model.transform = 1

    model.meshCount = auto_cast mesh_count
    model.meshes = make(type_of(model.meshes), model.meshCount)

    model.materialCount = 1
    model.materials = make(type_of(model.materials), model.materialCount)
    model.materials[0] = rl.LoadMaterialDefault()

    model.meshMaterial = make(type_of(model.meshMaterial), model.meshCount)
    model.meshMaterial[0] = 0

    return model
}

